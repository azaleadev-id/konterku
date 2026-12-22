import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_client.dart';
import '../../../core/printing/thermal_printer_service.dart';
import '../../history/data/history_repository.dart';
import '../../services/data/service_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import '../data/combined_receipt_document.dart';
import '../data/thermal_receipt_builder.dart';

class CombinedReceiptPreviewPage extends StatefulWidget {
  const CombinedReceiptPreviewPage({super.key, required this.items});

  final List<HistoryItem> items;

  @override
  State<CombinedReceiptPreviewPage> createState() =>
      _CombinedReceiptPreviewPageState();
}

class _CombinedReceiptPreviewPageState
    extends State<CombinedReceiptPreviewPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _textColor = Color(0xFF111827);

  final _historyRepository = const HistoryRepository();
  final _serviceRepository = const ServiceRepository();
  final _settingsRepository = const StoreSettingsRepository();
  List<CombinedReceiptEntry> _entries = const [];
  StoreSettings? _settings;
  String? _error;
  bool _isLoading = true;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final entriesFuture = Future.wait(widget.items.map(_loadEntry));
      final settingsFuture = _settingsRepository.load();
      final entries = await entriesFuture;
      final settings = await settingsFuture;
      if (!mounted) {
        return;
      }
      setState(() {
        _entries = entries;
        _settings = settings;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat Menu Kasir: $error');
    }
  }

  Future<CombinedReceiptEntry> _loadEntry(HistoryItem item) async {
    return switch (item.type) {
      HistoryType.sale => CombinedReceiptEntry(
        item: item,
        sale: await _historyRepository.fetchSaleDetail(item.id),
      ),
      HistoryType.service => CombinedReceiptEntry(
        item: item,
        service: await _serviceRepository.fetchServiceDetail(item.id),
      ),
      _ => throw StateError('Jenis transaksi tidak didukung untuk Menu Kasir.'),
    };
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _error = message;
      _isLoading = false;
    });
  }

  Future<Uint8List> _buildPdf() {
    return CombinedReceiptDocument.buildPdf(
      entries: _entries,
      settings: _settings ?? StoreSettings.defaults,
    );
  }

  Future<void> _sharePdf() async {
    final bytes = await _buildPdf();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'menu-kasir-${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  Future<void> _printBluetooth() async {
    final settings = _settings ?? StoreSettings.defaults;
    final address = settings.printerAddress.trim();
    if (address.isEmpty) {
      _showMessage('Pilih printer Bluetooth di Pengaturan terlebih dahulu.');
      return;
    }
    setState(() => _isPrinting = true);
    try {
      if (!await ThermalPrinterService.ensurePermissions()) {
        _showMessage('Izin Bluetooth ditolak.');
        return;
      }
      final connected = await ThermalPrinterService.isConnected()
          ? true
          : await ThermalPrinterService.connect(address);
      if (!connected) {
        _showMessage('Gagal konek ke printer.');
        return;
      }
      for (var copy = 0; copy < settings.copyCount; copy++) {
        final bytes = await ThermalReceiptBuilder.combinedReceipt(
          entries: _entries,
          settings: settings,
        );
        if (!await ThermalPrinterService.printBytes(bytes)) {
          _showMessage('Gagal mencetak dari Menu Kasir.');
          return;
        }
      }
      _showMessage('Menu Kasir berhasil dicetak.');
    } catch (error) {
      _showMessage('Gagal cetak: $error');
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: const Text('Menu Kasir'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _settings == null || _isLoading ? null : _sharePdf,
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan PDF',
          ),
        ],
      ),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_error != null) {
              return _ErrorState(message: _error!, onRetry: _load);
            }
            return Column(
              children: [
                Expanded(
                  child: PdfPreview(
                    key: ValueKey(
                      _entries.map((entry) => entry.item.id).join(':'),
                    ),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    allowPrinting: !_isPrinting,
                    allowSharing: !_isPrinting,
                    pdfFileName: 'menu-kasir.pdf',
                    build: (_) => _buildPdf(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isPrinting ? null : _printBluetooth,
                      icon: _isPrinting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.bluetooth_outlined),
                      label: Text(
                        _isPrinting ? 'Mencetak...' : 'Cetak Bluetooth',
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
