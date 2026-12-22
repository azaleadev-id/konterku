import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../../../core/printing/thermal_printer_service.dart';
import '../data/store_settings_repository.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _dangerColor = Color(0xFFDC2626);
  static const _textColor = Color(0xFF111827);
  static const _mutedColor = Color(0xFF6B7280);

  final _repository = const StoreSettingsRepository();
  final _formKey = GlobalKey<FormState>();
  final _storeNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _closingMessageController = TextEditingController();
  final _copyCountController = TextEditingController();
  final _printerNameController = TextEditingController();
  final _printerAddressController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPrinting = false;
  bool _showLogo = false;
  String _logoPath = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _addressController.dispose();
    _whatsappController.dispose();
    _closingMessageController.dispose();
    _copyCountController.dispose();
    _printerNameController.dispose();
    _printerAddressController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final settings = await _repository.load();
      if (!mounted) {
        return;
      }
      setState(() {
        _storeNameController.text = settings.storeName;
        _addressController.text = settings.address;
        _whatsappController.text = settings.whatsapp;
        _logoPath = settings.logoPath;
        _closingMessageController.text = settings.closingMessage;
        _copyCountController.text = settings.copyCount.toString();
        _printerNameController.text = settings.printerName;
        _printerAddressController.text = settings.printerAddress;
        _showLogo = settings.showLogo;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Gagal memuat pengaturan: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final previousPath = (await _repository.load()).logoPath;
      await _repository.save(
        StoreSettings(
          storeName: _storeNameController.text,
          address: _addressController.text,
          whatsapp: _whatsappController.text,
          logoPath: _logoPath,
          closingMessage: _closingMessageController.text,
          showLogo: _showLogo,
          copyCount: int.tryParse(_copyCountController.text) ?? 1,
          printerName: _printerNameController.text,
          printerAddress: _printerAddressController.text,
        ),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Pengaturan tersimpan')));
      Navigator.of(context).pop(true);
      if (previousPath.isNotEmpty && previousPath != _logoPath) {
        try {
          final previousFile = File(previousPath);
          if (await previousFile.exists()) await previousFile.delete();
        } catch (_) {
          // A leftover image is harmless if the platform prevents cleanup.
        }
      }
    } catch (error) {
      _showError('Gagal menyimpan pengaturan: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _pickPrinter() async {
    setState(() => _isPrinting = true);
    try {
      if (!await ThermalPrinterService.ensurePermissions()) {
        _showError('Izin Bluetooth ditolak.');
        return;
      }
      final devices = await ThermalPrinterService.pairedDevices();
      if (!mounted) {
        return;
      }
      if (devices.isEmpty) {
        _showError('Tidak ada printer Bluetooth yang terpasang/paired.');
        return;
      }
      final selected = await showDialog<Map<String, String>>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Pilih Printer Bluetooth'),
          children: devices
              .map(
                (device) => SimpleDialogOption(
                  onPressed: () => Navigator.of(context).pop(<String, String>{
                    'name': device.name,
                    'address': device.macAdress,
                  }),
                  child: Text('${device.name} (${device.macAdress})'),
                ),
              )
              .toList(),
        ),
      );
      if (selected != null) {
        _printerNameController.text = selected['name'] ?? '';
        _printerAddressController.text = selected['address'] ?? '';
      }
    } catch (error) {
      _showError('Gagal memuat printer: $error');
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  Future<void> _pickLogo() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 88,
      );
      if (picked == null) return;
      final imageBytes = await File(picked.path).readAsBytes();
      if (imageBytes.length > 5 * 1024 * 1024) {
        _showError('Ukuran logo maksimal 5 MB.');
        return;
      }
      final decoded = img.decodeImage(imageBytes);
      if (decoded == null) {
        _showError('File yang dipilih bukan gambar yang didukung.');
        return;
      }

      final directory = await getApplicationSupportDirectory();
      final resized = decoded.width > 1200
          ? img.copyResize(decoded, width: 1200)
          : decoded;
      final file = File(
        path.join(
          directory.path,
          'store-logo-${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );
      await file.writeAsBytes(img.encodeJpg(resized, quality: 88), flush: true);
      if (!mounted) return;
      setState(() => _logoPath = file.path);
    } catch (error) {
      _showError('Gagal memilih logo: $error');
    }
  }

  Future<void> _removeLogo() async {
    setState(() {
      _logoPath = '';
      _showLogo = false;
    });
  }

  Future<void> _testPrint() async {
    final address = _printerAddressController.text.trim();
    if (address.isEmpty) {
      _showError('Pilih printer Bluetooth terlebih dahulu.');
      return;
    }
    setState(() => _isPrinting = true);
    try {
      if (!await ThermalPrinterService.ensurePermissions()) {
        _showError('Izin Bluetooth ditolak.');
        return;
      }
      final connected = await ThermalPrinterService.isConnected()
          ? true
          : await ThermalPrinterService.connect(address);
      if (!connected) {
        _showError('Gagal konek ke printer.');
        return;
      }
      final profile = await CapabilityProfile.load();
      final generator = Generator(PaperSize.mm58, profile);
      var bytes = <int>[];
      bytes += generator.reset();
      bytes += generator.text(
        _storeNameController.text.trim().isEmpty
            ? 'Ganti nama toko'
            : _storeNameController.text.trim(),
        styles: const PosStyles(align: PosAlign.center, bold: true),
      );
      bytes += generator.text(
        'Tes cetak Bluetooth',
        styles: const PosStyles(align: PosAlign.center),
      );
      bytes += generator.feed(2);
      bytes += generator.cut();
      final printed = await ThermalPrinterService.printBytes(bytes);
      if (!printed) {
        _showError('Gagal cetak.');
        return;
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Tes cetak berhasil')));
    } catch (error) {
      _showError('Gagal cetak: $error');
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
  }

  void _showError(String message) {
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
        title: const Text('Pengaturan'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (_isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_error != null) {
              return _ErrorState(message: _error!, onRetry: _loadSettings);
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    _SectionCard(
                      title: 'Toko',
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _storeNameController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nama toko',
                              prefixIcon: Icon(Icons.storefront_outlined),
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _addressController,
                            minLines: 2,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Alamat',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _whatsappController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nomor WhatsApp',
                              prefixIcon: Icon(Icons.chat_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _LogoPicker(
                            imagePath: _logoPath,
                            onPick: _pickLogo,
                            onRemove: _removeLogo,
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Tampilkan logo di struk'),
                            value: _showLogo,
                            onChanged: _logoPath.isEmpty
                                ? null
                                : (value) {
                                    setState(() {
                                      _showLogo = value;
                                    });
                                  },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Struk',
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _closingMessageController,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Pesan penutup',
                              prefixIcon: Icon(Icons.notes_outlined),
                            ),
                            validator: _required,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _copyCountController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Jumlah salinan',
                              prefixIcon: Icon(Icons.copy_outlined),
                            ),
                            validator: (value) {
                              final count = int.tryParse(value ?? '') ?? 0;
                              if (count < 1 || count > 5) {
                                return 'Jumlah salinan 1 sampai 5';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SectionCard(
                      title: 'Printer',
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _printerNameController,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nama printer Bluetooth',
                              prefixIcon: Icon(Icons.print_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _printerAddressController,
                            decoration: const InputDecoration(
                              labelText: 'Alamat/MAC printer',
                              prefixIcon: Icon(Icons.bluetooth_outlined),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Icon(
                                Icons.receipt_long_outlined,
                                color: _mutedColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Ukuran kertas: thermal 58 mm',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: _mutedColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _isPrinting ? null : _pickPrinter,
                              icon: const Icon(
                                Icons.bluetooth_searching_outlined,
                              ),
                              label: Text(
                                _isPrinting
                                    ? 'Memuat...'
                                    : 'Pilih Printer Bluetooth',
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: (_isSaving || _isPrinting)
                                  ? null
                                  : _testPrint,
                              icon: const Icon(Icons.print_outlined),
                              label: Text(
                                _isPrinting ? 'Mencetak...' : 'Tes Cetak',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _isSaving ? null : _saveSettings,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(_isSaving ? 'Menyimpan...' : 'Simpan'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Wajib diisi';
    }
    return null;
  }
}

class _LogoPicker extends StatelessWidget {
  const _LogoPicker({
    required this.imagePath,
    required this.onPick,
    required this.onRemove,
  });

  final String imagePath;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final hasImage = imagePath.isNotEmpty && File(imagePath).existsSync();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FB),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
            ),
            child: hasImage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.file(
                      File(imagePath),
                      width: 70,
                      height: 70,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.grey,
                      ),
                    ),
                  )
                : const Icon(
                    Icons.image_outlined,
                    color: Colors.grey,
                    size: 30,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasImage ? 'Logo toko' : 'Belum ada logo',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'Pilih gambar dari galeri, maksimal 5 MB.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFF6B7280)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onPick,
                      icon: const Icon(Icons.upload_outlined, size: 18),
                      label: Text(hasImage ? 'Ganti logo' : 'Upload logo'),
                    ),
                    if (hasImage)
                      IconButton(
                        tooltip: 'Hapus logo',
                        onPressed: onRemove,
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _SettingsPageState._textColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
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
          color: _SettingsPageState._dangerColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: _SettingsPageState._dangerColor,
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
