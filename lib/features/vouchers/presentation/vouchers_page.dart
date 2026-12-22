import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_card_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../sales/presentation/sales_scanner_page.dart';
import '../data/voucher_repository.dart';

class VouchersPage extends StatefulWidget {
  const VouchersPage({super.key});

  @override
  State<VouchersPage> createState() => _VouchersPageState();
}

class _VouchersPageState extends State<VouchersPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _primaryColor = Color(0xFF2563EB);
  static const _successColor = Color(0xFF16A34A);
  static const _dangerColor = Color(0xFFDC2626);
  static const _textColor = Color(0xFF111827);
  static const _mutedColor = Color(0xFF6B7280);

  final _repository = const VoucherRepository();
  final _searchController = TextEditingController();

  List<VoucherItem> _vouchers = [];
  List<VoucherGroup> _voucherGroups = [];
  String? _error;
  bool _isLoading = true;

  List<VoucherGroup> get _filteredVoucherGroups {
    final query = _searchController.text;
    return _voucherGroups.where((group) => group.matchesQuery(query)).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadVouchers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVouchers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final vouchers = await _repository.fetchVouchers();
      if (!mounted) {
        return;
      }
      setState(() {
        _vouchers = vouchers;
        _voucherGroups = groupVoucherItems(vouchers);
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat voucher: $error');
    }
  }

  Future<void> _refreshVouchers() async {
    try {
      final vouchers = await _repository.fetchVouchers();
      if (!mounted) {
        return;
      }
      setState(() {
        _vouchers = vouchers;
        _voucherGroups = groupVoucherItems(vouchers);
        _error = null;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat voucher: $error');
    }
  }

  void _setError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _error = message;
    });
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddForm() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (context) => const VoucherFormPage()),
    );
    if (changed == true) {
      await _loadVouchers();
    }
  }

  Future<void> _openEditForm(VoucherItem voucher) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => VoucherFormPage(voucher: voucher),
      ),
    );
    if (changed == true) {
      await _loadVouchers();
    }
  }

  Future<void> _openSellForm([VoucherItem? voucher]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => VoucherSalePage(initialVoucher: voucher),
      ),
    );
    if (changed == true) {
      await _loadVouchers();
    }
  }

  Future<void> _confirmDelete(VoucherItem voucher) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus voucher ini?'),
        content: Text(
          '${voucher.displayName}\nBarcode: ${voucher.code}\n'
          'Stok: ${voucher.stock}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: _dangerColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) {
      return;
    }

    try {
      await _repository.deleteVoucher(voucher);
      await _loadVouchers();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Voucher berhasil dihapus')));
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Gagal menghapus voucher: $error');
    }
  }

  Future<void> _scanAndSell() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (context) => const SalesScannerPage()),
    );
    if (!mounted || code == null) {
      return;
    }
    final normalized = code.trim();
    final match = _vouchers.where((voucher) => voucher.code == normalized);
    if (match.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voucher dengan kode ini tidak ditemukan'),
        ),
      );
      return;
    }
    final voucher = match.first;
    if (voucher.stock <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Voucher ini sudah habis')));
      return;
    }
    await _openSellForm(voucher);
  }

  @override
  Widget build(BuildContext context) {
    final vouchers = _filteredVoucherGroups;

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: const Text('Voucher'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadVouchers,
            icon: const Icon(Icons.sync_outlined),
            tooltip: 'Refresh voucher',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddForm,
        icon: const Icon(Icons.add_outlined),
        label: const Text('Tambah'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshVouchers,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _ActionGrid(
                onAdd: _openAddForm,
                onSell: () => _openSellForm(),
                onScan: _scanAndSell,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Cari provider, voucher, atau kode',
                  prefixIcon: Icon(Icons.search_outlined),
                ),
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _ErrorState(message: _error!, onRetry: _loadVouchers)
              else if (vouchers.isEmpty)
                const _EmptyState(message: 'Belum ada stok voucher')
              else
                ...vouchers.map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _VoucherCard(
                      group: group,
                      onSell: _openSellForm,
                      onEdit: _openEditForm,
                      onDelete: _confirmDelete,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class VoucherFormPage extends StatefulWidget {
  const VoucherFormPage({super.key, this.voucher});

  final VoucherItem? voucher;

  @override
  State<VoucherFormPage> createState() => _VoucherFormPageState();
}

class _VoucherFormPageState extends State<VoucherFormPage> {
  static const _providers = [
    'Telkomsel',
    'Indosat',
    'XL',
    'Axis',
    'Tri',
    'Smartfren',
  ];

  final _repository = const VoucherRepository();
  final _formKey = GlobalKey<FormState>();
  final _providerController = TextEditingController(text: _providers.first);
  final _nameController = TextEditingController();
  final _packageController = TextEditingController();
  final _codeController = TextEditingController();
  final _costController = TextEditingController();
  final _priceController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  final List<VoucherSerialDraft> _barcodes = [];
  bool _isSaving = false;

  bool get _isEditing => widget.voucher != null;

  @override
  void initState() {
    super.initState();
    final voucher = widget.voucher;
    if (voucher != null) {
      _providerController.text = voucher.provider;
      _nameController.text = voucher.name;
      _packageController.text = voucher.packageName;
      _codeController.text = voucher.code;
      _costController.text = voucher.costPrice.toString();
      _priceController.text = voucher.sellingPrice.toString();
    }
  }

  @override
  void dispose() {
    _providerController.dispose();
    _nameController.dispose();
    _packageController.dispose();
    _codeController.dispose();
    _costController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _scanCode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (context) => const SalesScannerPage()),
    );
    if (!mounted || code == null) {
      return;
    }
    if (_isEditing) {
      setState(() {
        _codeController.text = code;
      });
    } else {
      _addBarcode(code);
    }
  }

  void _addBarcode(String value) {
    if (_isEditing) {
      return;
    }
    final barcode = value.trim();
    if (barcode.isEmpty) {
      return;
    }
    if (_barcodes.any(
      (existing) => existing.barcode.toLowerCase() == barcode.toLowerCase(),
    )) {
      _showError('Barcode ini sudah ditambahkan.');
      return;
    }
    setState(() {
      _barcodes.add(_repository.createSerialDraft(barcode));
      _codeController.clear();
    });
  }

  Future<void> _save() async {
    if (!_isEditing && _codeController.text.trim().isNotEmpty) {
      _addBarcode(_codeController.text);
    }
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _isSaving = true;
    });
    try {
      final values = (
        provider: _providerController.text.trim(),
        name: _nameController.text.trim(),
        package: _packageController.text.trim(),
        cost: parseIntValue(_costController.text),
        selling: parseIntValue(_priceController.text),
      );
      final voucher = widget.voucher;
      late final VoucherSaveResult result;
      if (voucher != null) {
        result = await _repository.updateVoucher(
          voucher: voucher,
          provider: values.provider,
          voucherName: values.name,
          packageName: values.package,
          code: _codeController.text.trim(),
          costPrice: values.cost,
          sellingPrice: values.selling,
          reason: ApiClient.isOwner ? null : _reasonController.text.trim(),
        );
      } else if (_barcodes.isNotEmpty) {
        result = await _repository.createVoucherBatch(
          provider: values.provider,
          voucherName: values.name,
          packageName: values.package,
          costPrice: values.cost,
          sellingPrice: values.selling,
          barcodes: List.of(_barcodes),
          reason: ApiClient.isOwner ? null : _reasonController.text.trim(),
        );
      } else {
        result = await _repository.createVoucher(
          provider: values.provider,
          voucherName: values.name,
          packageName: values.package,
          code: '',
          costPrice: values.cost,
          sellingPrice: values.selling,
          quantity: parseIntValue(_quantityController.text),
          reason: ApiClient.isOwner ? null : _reasonController.text.trim(),
        );
      }
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(!result.pendingApproval);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.pendingApproval
                ? 'Pengajuan voucher dikirim ke owner.'
                : _isEditing
                ? 'Voucher berhasil diperbarui'
                : 'Voucher tersimpan',
          ),
        ),
      );
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Gagal menyimpan voucher: $error');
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
    return Scaffold(
      backgroundColor: _VouchersPageState._backgroundColor,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Voucher' : 'Tambah Voucher'),
        centerTitle: false,
        backgroundColor: _VouchersPageState._backgroundColor,
        foregroundColor: _VouchersPageState._textColor,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Form(
            key: _formKey,
            child: _SectionCard(
              title: 'Data Voucher',
              child: Column(
                children: [
                  TextFormField(
                    controller: _providerController,
                    decoration: InputDecoration(
                      labelText: 'Provider',
                      prefixIcon: const Icon(Icons.cell_tower_outlined),
                      suffixIcon: PopupMenuButton<String>(
                        icon: const Icon(Icons.arrow_drop_down),
                        onSelected: (value) {
                          setState(() {
                            _providerController.text = value;
                          });
                        },
                        itemBuilder: (context) => _providers
                            .map(
                              (provider) => PopupMenuItem(
                                value: provider,
                                child: Text(provider),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama / Jenis Voucher',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _packageController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nominal / Paket',
                      prefixIcon: Icon(Icons.data_usage_outlined),
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _codeController,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: _addBarcode,
                          decoration: const InputDecoration(
                            labelText: 'Barcode / Serial',
                            prefixIcon: Icon(Icons.qr_code_2_outlined),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _scanCode,
                        icon: const Icon(Icons.qr_code_scanner_outlined),
                        tooltip: 'Scan barcode voucher',
                      ),
                      if (!_isEditing)
                        IconButton(
                          onPressed: () => _addBarcode(_codeController.text),
                          icon: const Icon(Icons.add_circle_outline),
                          tooltip: 'Tambah barcode',
                        ),
                    ],
                  ),
                  if (!_isEditing && _barcodes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${_barcodes.length} barcode dipindai; stok dihitung otomatis.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final serial in _barcodes)
                          InputChip(
                            label: Text(serial.barcode),
                            onDeleted: _isSaving
                                ? null
                                : () =>
                                      setState(() => _barcodes.remove(serial)),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (ApiClient.isOwner)
                    _NumberField(
                      controller: _costController,
                      label: 'Modal',
                      icon: Icons.shopping_bag_outlined,
                    ),
                  if (ApiClient.isOwner) const SizedBox(height: 14),
                  _NumberField(
                    controller: _priceController,
                    label: 'Harga Jual',
                    icon: Icons.sell_outlined,
                  ),
                  const SizedBox(height: 14),
                  if (!_isEditing && _barcodes.isEmpty)
                    _NumberField(
                      controller: _quantityController,
                      label: 'Jumlah stok tanpa barcode',
                      icon: Icons.inventory_2_outlined,
                      prefixText: null,
                    ),
                  if (!ApiClient.isOwner) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _reasonController,
                      maxLength: 500,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Alasan pengajuan',
                        prefixIcon: Icon(Icons.edit_note_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Alasan pengajuan wajib diisi.';
                        }
                        if (value.length > 500) {
                          return 'Maksimal 500 karakter.';
                        }
                        return null;
                      },
                    ),
                  ],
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
                      label: Text(
                        _isSaving
                            ? 'Menyimpan...'
                            : _isEditing
                            ? 'Simpan Perubahan'
                            : 'Simpan',
                      ),
                    ),
                  ),
                ],
              ),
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
}

class VoucherSalePage extends StatefulWidget {
  const VoucherSalePage({super.key, this.initialVoucher});

  final VoucherItem? initialVoucher;

  @override
  State<VoucherSalePage> createState() => _VoucherSalePageState();
}

class _VoucherSalePageState extends State<VoucherSalePage> {
  final _repository = const VoucherRepository();
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  List<VoucherItem> _vouchers = [];
  VoucherItem? _selectedVoucher;
  String? _error;
  bool _isLoading = true;
  bool _isSaving = false;

  int get _quantity => parseIntValue(_quantityController.text);
  int get _sellingPrice => parseIntValue(_priceController.text);
  int get _profit {
    final voucher = _selectedVoucher;
    if (voucher == null) {
      return 0;
    }
    return (_sellingPrice - voucher.costPrice) * _quantity;
  }

  @override
  void initState() {
    super.initState();
    _loadVouchers();
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadVouchers() async {
    try {
      final vouchers = await _repository.fetchVouchers();
      if (!mounted) {
        return;
      }
      final available = vouchers.where((voucher) => voucher.stock > 0).toList();
      final initial = widget.initialVoucher;
      VoucherItem? selected;
      if (initial == null) {
        selected = available.isEmpty ? null : available.first;
      } else {
        for (final voucher in available) {
          if (voucher.id == initial.id) {
            selected = voucher;
            break;
          }
        }
      }
      setState(() {
        _vouchers = available;
        _selectedVoucher = selected;
        _priceController.text = selected?.sellingPrice.toString() ?? '';
        _isLoading = false;
      });
    } on ApiException catch (error) {
      _setError(error.message);
    } catch (error) {
      _setError('Gagal memuat voucher: $error');
    }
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

  Future<void> _scanVoucher() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (context) => const SalesScannerPage()),
    );
    if (!mounted || code == null) {
      return;
    }
    final match = _vouchers.where((voucher) => voucher.code == code.trim());
    if (match.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voucher tidak ditemukan atau stok habis'),
        ),
      );
      return;
    }
    setState(() {
      _selectedVoucher = match.first;
      _priceController.text = match.first.sellingPrice.toString();
    });
  }

  Future<void> _sell() async {
    final voucher = _selectedVoucher;
    if (_isSaving || voucher == null) {
      return;
    }
    if (_quantity <= 0) {
      _showError('Jumlah harus lebih dari 0');
      return;
    }
    if (_quantity > voucher.stock) {
      _showError('Stok tidak cukup. Tersedia ${voucher.stock}.');
      return;
    }
    if (_sellingPrice <= 0) {
      _showError('Harga jual harus valid');
      return;
    }
    setState(() {
      _isSaving = true;
    });
    try {
      await _repository.sellVoucher(
        voucher: voucher,
        quantity: _quantity,
        sellingPrice: _sellingPrice,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Voucher berhasil dijual')));
    } on ApiException catch (error) {
      _showError(error.message);
    } catch (error) {
      _showError('Gagal menjual voucher: $error');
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
    final voucher = _selectedVoucher;
    final profitColor = _profit >= 0
        ? _VouchersPageState._successColor
        : _VouchersPageState._dangerColor;
    return Scaffold(
      backgroundColor: _VouchersPageState._backgroundColor,
      appBar: AppBar(
        title: const Text('Jual Voucher'),
        centerTitle: false,
        backgroundColor: _VouchersPageState._backgroundColor,
        foregroundColor: _VouchersPageState._textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _scanVoucher,
            icon: const Icon(Icons.qr_code_scanner_outlined),
            tooltip: 'Scan voucher',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: _isLoading
              ? const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                )
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _loadVouchers)
              : _vouchers.isEmpty
              ? const _EmptyState(message: 'Belum ada stok voucher tersedia')
              : _SectionCard(
                  title: 'Transaksi Voucher',
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: voucher?.id,
                        decoration: const InputDecoration(
                          labelText: 'Voucher',
                          prefixIcon: Icon(Icons.confirmation_number_outlined),
                        ),
                        items: _vouchers.map((item) {
                          return DropdownMenuItem(
                            value: item.id,
                            child: Text(
                              '${item.displayName} · ${item.code.isEmpty ? 'Tanpa barcode' : item.code}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (id) {
                          final selected = _vouchers.firstWhere(
                            (item) => item.id == id,
                          );
                          setState(() {
                            _selectedVoucher = selected;
                            _priceController.text = selected.sellingPrice
                                .toString();
                          });
                        },
                      ),
                      const SizedBox(height: 14),
                      _NumberField(
                        controller: _quantityController,
                        label: 'Jumlah',
                        icon: Icons.inventory_2_outlined,
                        prefixText: null,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      _NumberField(
                        controller: _priceController,
                        label: 'Harga Jual Satuan',
                        icon: Icons.sell_outlined,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      if (ApiClient.isOwner && voucher != null)
                        _InfoLine(
                          label: 'Modal Satuan',
                          value: formatRupiah(voucher.costPrice),
                        ),
                      const SizedBox(height: 10),
                      if (ApiClient.isOwner)
                        _InfoLine(
                          label: _profit >= 0 ? 'Keuntungan' : 'Kerugian',
                          value: formatRupiah(_profit.abs()),
                          valueColor: profitColor,
                        ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _isSaving ? null : _sell,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sell_outlined),
                          label: Text(_isSaving ? 'Menyimpan...' : 'Jual'),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ActionGrid extends StatelessWidget {
  const _ActionGrid({
    required this.onAdd,
    required this.onSell,
    required this.onScan,
  });

  final VoidCallback onAdd;
  final VoidCallback onSell;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final actions = [
      _ActionItem('Tambah Voucher', Icons.add_outlined, onAdd),
      _ActionItem('Jual Voucher', Icons.sell_outlined, onSell),
      _ActionItem('Scan', Icons.qr_code_scanner_outlined, onScan),
    ];
    return Row(
      children: List.generate(actions.length, (index) {
        final item = actions[index];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: index == actions.length - 1 ? 0 : 8,
            ),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      Icon(item.icon, color: _VouchersPageState._primaryColor),
                      const SizedBox(height: 8),
                      Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: _VouchersPageState._textColor,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({
    required this.group,
    required this.onSell,
    required this.onEdit,
    required this.onDelete,
  });

  final VoucherGroup group;
  final ValueChanged<VoucherItem> onSell;
  final ValueChanged<VoucherItem> onEdit;
  final ValueChanged<VoucherItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final stockColor = group.stock <= 0
        ? _VouchersPageState._dangerColor
        : group.stock <= 3
        ? const Color(0xFFF97316)
        : _VouchersPageState._successColor;
    final cardColor = AppCardColors.forKey(group.displayName);
    return Material(
      color: cardColor.withValues(alpha: 0.24),
      borderRadius: BorderRadius.circular(16),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          title: Row(
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                color: AppCardColors.ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  group.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: _VouchersPageState._textColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${group.stock} stok',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: stockColor, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          subtitle: Text('${group.items.length} barcode dalam jenis ini'),
          children: [
            Row(
              children: [
                if (ApiClient.isOwner)
                  Expanded(
                    child: _MetricBlock(
                      label: 'Modal',
                      value: formatRupiah(group.costPrice),
                    ),
                  ),
                if (ApiClient.isOwner) const SizedBox(width: 10),
                Expanded(
                  child: _MetricBlock(
                    label: 'Harga Jual',
                    value: formatRupiah(group.sellingPrice),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final voucher in group.items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  voucher.code.isEmpty
                      ? 'Stok tanpa barcode'
                      : 'Barcode: ${voucher.code}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  voucher.stock > 0
                      ? 'Tersedia: ${voucher.stock}'
                      : 'Habis atau sudah terjual',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () => onEdit(voucher),
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Edit voucher ini',
                    ),
                    IconButton(
                      onPressed: voucher.stock > 0
                          ? () => onSell(voucher)
                          : null,
                      icon: const Icon(Icons.sell_outlined),
                      tooltip: 'Jual voucher ini',
                    ),
                    IconButton(
                      onPressed: voucher.stock > 0
                          ? () => onDelete(voucher)
                          : null,
                      icon: const Icon(Icons.delete_outline),
                      color: _VouchersPageState._dangerColor,
                      tooltip: 'Hapus voucher ini',
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.icon,
    this.prefixText = 'Rp ',
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? prefixText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefixText,
        prefixIcon: Icon(icon),
      ),
      validator: (value) {
        if (parseIntValue(value) <= 0) {
          return '$label harus lebih dari 0';
        }
        return null;
      },
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.valueColor = _VouchersPageState._textColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _VouchersPageState._mutedColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: valueColor, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _VouchersPageState._backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: _VouchersPageState._mutedColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _VouchersPageState._textColor,
                fontWeight: FontWeight.w900,
              ),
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
              color: _VouchersPageState._textColor,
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

class _ActionItem {
  const _ActionItem(this.label, this.icon, this.onTap);

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      child: Center(
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _VouchersPageState._mutedColor,
            fontWeight: FontWeight.w700,
          ),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _VouchersPageState._dangerColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _VouchersPageState._dangerColor,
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
    );
  }
}
