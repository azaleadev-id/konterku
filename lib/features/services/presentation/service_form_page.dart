import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_card_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../products/data/product.dart';
import '../../products/data/product_api_repository.dart';
import '../data/service_repository.dart';
import 'service_item_picker_sheet.dart';

class ServiceFormPage extends StatefulWidget {
  const ServiceFormPage({super.key});

  @override
  State<ServiceFormPage> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<ServiceFormPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _primaryColor = Color(0xFF2563EB);
  static const _textColor = Color(0xFF111827);
  static const _mutedColor = Color(0xFF6B7280);

  final _repository = const ServiceRepository();
  final _productRepository = const ProductApiRepository();
  final _serviceId = const Uuid().v4();
  final _formKey = GlobalKey<FormState>();
  final _deviceController = TextEditingController();
  final _deviceFocusNode = FocusNode();
  final _workController = TextEditingController();
  final _priceController = TextEditingController();
  final _partsCostController = TextEditingController(text: '0');
  final _deliveryController = TextEditingController(text: '0');
  final _customerController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _downPaymentController = TextEditingController();
  final _warrantyValueController = TextEditingController(text: '24');

  List<ServicePreset> _presets = [];
  List<Product> _availableSpareparts = [];
  List<ServiceItemDraft> _selectedSparepartItems = [];
  ServiceInitialPayment _initialPayment = ServiceInitialPayment.unpaid;
  String _initialPaymentMethod = 'cash';
  String _warrantyUnit = 'hour';
  bool _hasWarranty = false;
  bool _isSaving = false;
  bool _isLoadingSpareparts = false;

  int get _servicePrice => parseIntValue(_priceController.text);
  int get _partsCost => parseIntValue(_partsCostController.text);
  int get _deliveryCost => parseIntValue(_deliveryController.text);
  int get _downPayment => parseIntValue(_downPaymentController.text);
  int get _invoiceTotal => _servicePrice;
  int get _selectedSparepartQuantity =>
      _selectedSparepartItems.fold(0, (total, item) => total + item.quantity);
  int get _selectedSparepartCost {
    final costById = {
      for (final product in _availableSpareparts) product.id: product.costPrice,
    };
    return _selectedSparepartItems.fold(
      0,
      (total, item) => total + (costById[item.productId] ?? 0) * item.quantity,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadPresets();
  }

  @override
  void dispose() {
    _deviceController.dispose();
    _deviceFocusNode.dispose();
    _workController.dispose();
    _priceController.dispose();
    _partsCostController.dispose();
    _deliveryController.dispose();
    _customerController.dispose();
    _customerPhoneController.dispose();
    _downPaymentController.dispose();
    _warrantyValueController.dispose();
    super.dispose();
  }

  Future<void> _openSparepartPicker() async {
    if (_isSaving || _isLoadingSpareparts) {
      return;
    }

    setState(() {
      _isLoadingSpareparts = true;
    });
    try {
      final products = await _productRepository.fetchProducts(activeOnly: true);
      final spareparts = products
          .where(
            (product) => product.category.trim().toLowerCase() == 'sparepart',
          )
          .toList();
      if (!mounted) {
        return;
      }
      if (spareparts.isEmpty) {
        _showError('Belum ada sparepart aktif di stok.');
        return;
      }

      setState(() {
        _availableSpareparts = spareparts;
        _isLoadingSpareparts = false;
      });
      final initialQuantities = {
        for (final item in _selectedSparepartItems)
          item.productId: item.quantity,
      };
      final selectedItems = await showModalBottomSheet<List<ServiceItemDraft>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => ServiceItemPickerSheet(
          products: spareparts,
          initialQuantities: initialQuantities,
          allowEmptySelection: true,
        ),
      );
      if (!mounted || selectedItems == null) {
        return;
      }
      setState(() {
        _selectedSparepartItems = selectedItems;
      });
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Gagal memuat sparepart: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingSpareparts = false;
        });
      }
    }
  }

  Future<void> _loadPresets() async {
    try {
      final presets = await _repository.fetchPresets();
      if (!mounted) {
        return;
      }
      setState(() {
        _presets = presets;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showError('Gagal memuat daftar model tersimpan: $error');
    }
  }

  List<String> get _deviceOptions {
    final seen = <String>{};
    return [
      for (final preset in _presets)
        if (preset.deviceName.trim().isNotEmpty &&
            seen.add(preset.deviceName.trim().toLowerCase()))
          preset.deviceName.trim(),
    ];
  }

  ServicePreset? get _matchingPreset {
    final device = _deviceController.text.trim().toLowerCase();
    final work = _workController.text.trim().toLowerCase();
    if (device.isEmpty || work.isEmpty) {
      return null;
    }
    for (final preset in _presets) {
      if (preset.deviceName.toLowerCase() == device &&
          preset.serviceName.toLowerCase() == work) {
        return preset;
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await _repository.createService(
        id: _serviceId,
        deviceName: _deviceController.text.trim(),
        serviceName: _workController.text.trim(),
        servicePrice: _servicePrice,
        partsCost: ApiClient.isOwner ? _partsCost : 0,
        deliveryCost: _deliveryCost,
        customerName: _customerController.text.trim(),
        customerWhatsapp: _customerPhoneController.text.trim(),
        warrantyValue: _hasWarranty
            ? parseIntValue(_warrantyValueController.text)
            : null,
        warrantyUnit: _hasWarranty ? _warrantyUnit : null,
        initialPayment: _initialPayment,
        downPayment: _downPayment,
        paymentMethod: _initialPaymentMethod,
        items: _selectedSparepartItems,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Servis berhasil disimpan')));
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Gagal menyimpan servis: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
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
    final preset = _matchingPreset;
    final warrantyUnitLabel = _warrantyUnit == 'day' ? 'hari' : 'jam';

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: const Text('Servis HP'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                _SectionCard(
                  title: 'Data Servis',
                  child: Column(
                    children: [
                      Autocomplete<String>(
                        textEditingController: _deviceController,
                        focusNode: _deviceFocusNode,
                        optionsBuilder: (value) {
                          final query = value.text.trim().toLowerCase();
                          if (query.isEmpty) {
                            return const Iterable<String>.empty();
                          }
                          return _deviceOptions
                              .where(
                                (option) =>
                                    option.toLowerCase().contains(query),
                              )
                              .take(8);
                        },
                        onSelected: (_) => setState(() {}),
                        fieldViewBuilder:
                            (context, controller, focusNode, onFieldSubmitted) {
                              return TextFormField(
                                controller: controller,
                                focusNode: focusNode,
                                textInputAction: TextInputAction.next,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Merk & Model HP',
                                  prefixIcon: Icon(
                                    Icons.phone_android_outlined,
                                  ),
                                ),
                                validator: _required,
                              );
                            },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _workController,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Pekerjaan',
                          prefixIcon: Icon(Icons.build_outlined),
                        ),
                        validator: _required,
                      ),
                      if (preset != null) ...[
                        const SizedBox(height: 10),
                        _PresetSuggestion(
                          preset: preset,
                          onUse: () {
                            setState(() {
                              _priceController.text = preset.servicePrice
                                  .toString();
                              _partsCostController.text = preset.partsCost
                                  .toString();
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Biaya Servis',
                          prefixText: 'Rp ',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        validator: _positiveNumber,
                      ),
                      const SizedBox(height: 14),
                      if (ApiClient.isOwner)
                        TextFormField(
                          controller: _partsCostController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: 'Modal Sparepart (opsional)',
                            prefixText: 'Rp ',
                            prefixIcon: Icon(Icons.inventory_2_outlined),
                            helperText: 'Input manual; pilih sparepart stok lewat ikon dropdown.',
                            suffixIcon: IconButton(
                              onPressed: _isSaving || _isLoadingSpareparts
                                  ? null
                                  : _openSparepartPicker,
                              icon: _isLoadingSpareparts
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.arrow_drop_down_circle_outlined,
                                    ),
                              tooltip: 'Pilih sparepart dari stok',
                            ),
                          ),
                          validator: _zeroOrPositiveNumber,
                        ),
                      if (ApiClient.isOwner &&
                          _selectedSparepartItems.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$_selectedSparepartQuantity unit dipilih · '
                            'Modal stok ${formatRupiah(_selectedSparepartCost)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: _mutedColor),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _deliveryController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Ongkir Sparepart',
                          prefixText: 'Rp ',
                          prefixIcon: Icon(Icons.local_shipping_outlined),
                        ),
                        validator: _zeroOrPositiveNumber,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _customerController,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Nama Pelanggan',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _customerPhoneController,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Nomor HP Pelanggan (opsional)',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Material(
                        color: Colors.white,
                        child: SwitchListTile(
                          value: _hasWarranty,
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Garansi'),
                          subtitle: Text(
                            _hasWarranty
                                ? '${_warrantyValueController.text} $warrantyUnitLabel'
                                : 'Tidak Ada',
                          ),
                          secondary: const Icon(Icons.verified_user_outlined),
                          onChanged: (value) {
                            setState(() {
                              _hasWarranty = value;
                            });
                          },
                        ),
                      ),
                      if (_hasWarranty) ...[
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _warrantyValueController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Durasi Garansi',
                                  prefixIcon: Icon(Icons.timelapse_outlined),
                                ),
                                validator: (value) {
                                  if (parseIntValue(value) <= 0) {
                                    return 'Durasi harus lebih dari 0';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _warrantyUnit,
                                decoration: const InputDecoration(
                                  labelText: 'Satuan',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'hour',
                                    child: Text('Jam'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'day',
                                    child: Text('Hari'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) {
                                    return;
                                  }
                                  setState(() {
                                    _warrantyUnit = value;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Pembayaran Awal',
                  child: Column(
                    children: [
                      SegmentedButton<ServiceInitialPayment>(
                        segments: const [
                          ButtonSegment(
                            value: ServiceInitialPayment.unpaid,
                            label: Text('Belum'),
                          ),
                          ButtonSegment(
                            value: ServiceInitialPayment.downPayment,
                            label: Text('DP'),
                          ),
                          ButtonSegment(
                            value: ServiceInitialPayment.paid,
                            label: Text('Lunas'),
                          ),
                        ],
                        selected: {_initialPayment},
                        showSelectedIcon: false,
                        onSelectionChanged: (selected) {
                          setState(() {
                            _initialPayment = selected.first;
                          });
                        },
                      ),
                      if (_initialPayment ==
                          ServiceInitialPayment.downPayment) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _downPaymentController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Nominal DP',
                            prefixText: 'Rp ',
                            prefixIcon: Icon(Icons.savings_outlined),
                          ),
                          validator: (value) {
                            final amount = parseIntValue(value);
                            if (amount <= 0) {
                              return 'DP harus valid';
                            }
                            if (amount > _invoiceTotal) {
                              return 'DP melebihi total tagihan';
                            }
                            return null;
                          },
                        ),
                      ],
                      if (_initialPayment != ServiceInitialPayment.unpaid) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: _initialPaymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'Metode pembayaran',
                            prefixIcon: Icon(Icons.payment_outlined),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'cash',
                              child: Text('Tunai'),
                            ),
                            DropdownMenuItem(
                              value: 'transfer',
                              child: Text('Transfer'),
                            ),
                            DropdownMenuItem(
                              value: 'qris',
                              child: Text('QRIS'),
                            ),
                          ],
                          onChanged: (value) => setState(
                            () => _initialPaymentMethod = value ?? 'cash',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _SummaryRow(
                        label: 'Total Tagihan',
                        value: formatRupiah(_invoiceTotal),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Servis'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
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

  String? _positiveNumber(String? value) {
    if (parseIntValue(value) <= 0) {
      return 'Nilai harus valid';
    }
    return null;
  }

  String? _zeroOrPositiveNumber(String? value) {
    if (parseIntValue(value) < 0) {
      return 'Nilai tidak valid';
    }
    return null;
  }
}

class _PresetSuggestion extends StatelessWidget {
  const _PresetSuggestion({required this.preset, required this.onUse});

  final ServicePreset preset;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _ServiceFormPageState._primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Biaya sebelumnya ${formatRupiah(preset.servicePrice)}'
              '${ApiClient.isOwner ? ' - modal ${formatRupiah(preset.partsCost)}' : ''}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _ServiceFormPageState._textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(onPressed: onUse, child: const Text('Pakai')),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _ServiceFormPageState._mutedColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: _ServiceFormPageState._textColor,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accentColor = AppCardColors.forKey(title);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor, width: 2),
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
              color: _ServiceFormPageState._textColor,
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
