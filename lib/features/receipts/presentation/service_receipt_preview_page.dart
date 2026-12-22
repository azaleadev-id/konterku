import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../core/network/api_client.dart';
import '../../../core/printing/thermal_printer_service.dart';
import '../../products/data/product_api_repository.dart';
import '../../services/data/service_repository.dart';
import '../../services/presentation/service_item_picker_sheet.dart';
import '../../settings/data/store_settings_repository.dart';
import '../data/service_receipt_document.dart';
import '../data/thermal_receipt_builder.dart';

class ServiceReceiptPreviewPage extends StatefulWidget {
  const ServiceReceiptPreviewPage({super.key, required this.detail});

  final ServiceDetail detail;

  @override
  State<ServiceReceiptPreviewPage> createState() =>
      _ServiceReceiptPreviewPageState();
}

class _ServiceReceiptPreviewPageState extends State<ServiceReceiptPreviewPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _textColor = Color(0xFF111827);
  static const _dangerColor = Color(0xFFDC2626);

  final _settingsRepository = const StoreSettingsRepository();
  final _productRepository = const ProductApiRepository();
  final _serviceRepository = const ServiceRepository();
  late ServiceDetail _detail;
  StoreSettings? _settings;
  String? _error;
  bool _isPrinting = false;
  bool _isAddingItems = false;
  final List<ServiceItemDraft> _pendingItems = [];

  @override
  void initState() {
    super.initState();
    _detail = widget.detail;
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
    return ServiceReceiptDocument.buildPdf(detail: _detail, settings: settings);
  }

  Future<void> _sharePdf() async {
    final bytes = await _buildPdf();
    final number = _detail.service.serviceNumber;
    await Printing.sharePdf(
      bytes: bytes,
      filename:
          'struk-servis-${number.isEmpty ? _detail.service.id : number}.pdf',
    );
  }

  Future<void> _addItems() async {
    if (_isAddingItems || _isPrinting) {
      return;
    }
    setState(() => _isAddingItems = true);
    try {
      final products = await _productRepository.fetchProducts(activeOnly: true);
      if (!mounted) {
        return;
      }
      if (products.isEmpty) {
        _showMessage('Belum ada barang aktif untuk ditambahkan.');
        return;
      }
      final selectedItems = await showModalBottomSheet<List<ServiceItemDraft>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ServiceItemPickerSheet(products: products),
      );
      if (!mounted || selectedItems == null || selectedItems.isEmpty) {
        return;
      }
      _pendingItems.addAll(selectedItems);
      final updatedDetail = await _serviceRepository.addItems(
        serviceId: _detail.service.id,
        items: List.unmodifiable(_pendingItems),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = updatedDetail;
        _pendingItems.clear();
      });
      _showMessage('Barang ditambahkan ke tagihan servis.');
    } on ApiException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Gagal menambahkan barang: $error');
    } finally {
      if (mounted) {
        setState(() => _isAddingItems = false);
      }
    }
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
        final bytes = await ThermalReceiptBuilder.serviceReceipt(
          detail: _detail,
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
        title: const Text('Preview Struk Servis'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _isAddingItems || _isPrinting ? null : _addItems,
            tooltip: 'Tambah barang atau sparepart ke servis',
            icon: _isAddingItems
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_shopping_cart_outlined),
          ),
          IconButton(
            onPressed: _settings == null || _isAddingItems ? null : _sharePdf,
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
                    key: ValueKey(
                      '${_detail.service.id}:${_detail.items.length}:'
                      '${_detail.service.invoiceTotal}',
                    ),
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    allowPrinting: !_isAddingItems,
                    allowSharing: !_isAddingItems,
                    pdfFileName:
                        'struk-servis-${_detail.service.serviceNumber}.pdf',
                    build: (_) => _buildPdf(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isPrinting || _isAddingItems
                          ? null
                          : _printBluetooth,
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
          color: _ServiceReceiptPreviewPageState._dangerColor.withValues(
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
                color: _ServiceReceiptPreviewPageState._dangerColor,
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
