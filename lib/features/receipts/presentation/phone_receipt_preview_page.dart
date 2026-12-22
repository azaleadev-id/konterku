import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../core/printing/thermal_printer_service.dart';
import '../../phones/data/phone_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import '../data/phone_receipt_document.dart';
import '../data/thermal_receipt_builder.dart';

class PhoneReceiptPreviewPage extends StatefulWidget {
  const PhoneReceiptPreviewPage({super.key, required this.phone});

  final PhoneStockItem phone;

  @override
  State<PhoneReceiptPreviewPage> createState() =>
      _PhoneReceiptPreviewPageState();
}

class _PhoneReceiptPreviewPageState extends State<PhoneReceiptPreviewPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _textColor = Color(0xFF111827);
  static const _dangerColor = Color(0xFFDC2626);

  final _settingsRepository = const StoreSettingsRepository();
  StoreSettings? _settings;
  String? _error;
  bool _isPrinting = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _settingsRepository.load();
      if (!mounted) {
        return;
      }
      setState(() {
        _settings = settings;
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Gagal memuat pengaturan struk: $error';
      });
    }
  }

  Future<Uint8List> _buildPdf() {
    final settings = _settings ?? StoreSettings.defaults;
    return PhoneReceiptDocument.buildPdf(
      phone: widget.phone,
      settings: settings,
    );
  }

  Future<void> _sharePdf() async {
    final bytes = await _buildPdf();
    final number = widget.phone.phoneCode;
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'struk-hp-${number.isEmpty ? widget.phone.id : number}.pdf',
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
      for (var i = 0; i < settings.copyCount; i++) {
        final bytes = await ThermalReceiptBuilder.phoneReceipt(
          phone: widget.phone,
          settings: settings,
        );
        final printed = await ThermalPrinterService.printBytes(bytes);
        if (!printed) {
          _showMessage('Gagal cetak.');
          return;
        }
      }
      _showMessage('Berhasil cetak ${settings.copyCount} salinan.');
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
        title: const Text('Preview Struk HP'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _settings == null ? null : _sharePdf,
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Bagikan PDF',
          ),
        ],
      ),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_error != null) {
              return _ErrorState(message: _error!, onRetry: _loadSettings);
            }
            if (_settings == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Column(
              children: [
                Expanded(
                  child: PdfPreview(
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    allowPrinting: true,
                    allowSharing: true,
                    pdfFileName: 'struk-hp-${widget.phone.phoneCode}.pdf',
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
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _PhoneReceiptPreviewPageState._dangerColor.withValues(
            alpha: 0.08,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: _PhoneReceiptPreviewPageState._dangerColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_outlined),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
