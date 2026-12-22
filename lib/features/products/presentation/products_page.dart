import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/theme/app_card_colors.dart';
import '../../sales/presentation/sales_scanner_page.dart';
import '../data/product.dart';
import '../data/product_api_repository.dart';
import 'change_requests_page.dart';
import 'product_form_page.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  static const _backgroundColor = Color(0xFFF6F7FB);
  static const _primaryColor = Color(0xFF2563EB);
  static const _successColor = Color(0xFF16A34A);
  static const _warningColor = Color(0xFFF97316);
  static const _dangerColor = Color(0xFFDC2626);
  static const _textColor = Color(0xFF111827);
  static const _mutedColor = Color(0xFF6B7280);
  static const _categories = [
    'Semua',
    'Barang',
    'Kartu Perdana',
    'Pulsa',
    'Paket Data',
    'Voucher',
    'Sparepart',
  ];

  final _repository = const ProductApiRepository();
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';
  var _isLoading = true;
  String? _errorMessage;
  List<Product> _products = [];

  List<Product> get _filteredProducts {
    final query = _searchController.text.trim().toLowerCase();

    return _products.where((product) {
      final matchesCategory =
          _selectedCategory == 'Semua' || product.category == _selectedCategory;
      final matchesQuery =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.barcode.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  int get _trackedStockModal => _products
      .where((product) => product.isActive && product.trackStock)
      .fold(0, (total, product) => total + product.costPrice * product.stock);

  int get _trackedStockQuantity => _products
      .where((product) => product.isActive && product.trackStock)
      .fold(0, (total, product) => total + product.stock);

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final products = await _repository.fetchProducts();
      if (!mounted) {
        return;
      }
      setState(() {
        _products = products;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _openAddProduct({String initialBarcode = ''}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => ProductFormPage(initialBarcode: initialBarcode),
      ),
    );

    if (saved == true) {
      await _loadProducts();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.isOwner
                ? 'Barang berhasil ditambahkan.'
                : 'Permintaan barang dan stok dikirim ke owner.',
          ),
        ),
      );
    }
  }

  Future<void> _openStockIn() async {
    final eligible = _products
        .where((product) => product.isActive && product.trackStock)
        .toList();
    if (eligible.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada barang aktif yang melacak stok.'),
        ),
      );
      return;
    }
    final draft = await showDialog<_StockInDraft>(
      context: context,
      builder: (context) =>
          _StockInDialog(products: eligible, isOwner: ApiClient.isOwner),
    );
    if (draft == null) return;
    try {
      final requested = await _repository.stockIn(
        product: draft.product,
        quantity: draft.quantity,
        costPrice: draft.costPrice,
        reason: draft.reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            requested
                ? 'Permintaan stok dikirim. Stok bertambah setelah disetujui owner.'
                : 'Stok masuk berhasil dicatat.',
          ),
        ),
      );
      if (!requested) await _loadProducts();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _openEditProduct(Product product) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => ProductFormPage(product: product),
      ),
    );

    if (saved == true) {
      await _loadProducts();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.isOwner
                ? 'Barang berhasil diperbarui.'
                : 'Permintaan perubahan dikirim ke owner.',
          ),
        ),
      );
    }
  }

  Future<void> _scanProduct() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (context) => const SalesScannerPage()),
    );

    if (!mounted || code == null) {
      return;
    }

    Product? product;
    for (final item in _products) {
      if (item.barcode == code) {
        product = item;
        break;
      }
    }
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Barang dengan barcode ini belum terdaftar'),
          action: ApiClient.isOwner
              ? SnackBarAction(
                  label: 'Tambah',
                  onPressed: () => _openAddProduct(initialBarcode: code),
                )
              : null,
        ),
      );
      return;
    }

    _openEditProduct(product);
  }

  Future<void> _confirmDelete(Product product) async {
    final reasonController = TextEditingController();
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              ApiClient.isOwner ? 'Hapus barang ini?' : 'Ajukan hapus barang?',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name),
                if (!ApiClient.isOwner) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Barang tetap aktif sampai owner menyetujui permintaan.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonController,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Alasan wajib',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed:
                    !ApiClient.isOwner && reasonController.text.trim().isEmpty
                    ? null
                    : () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: _dangerColor,
                  foregroundColor: Colors.white,
                ),
                child: Text(ApiClient.isOwner ? 'Hapus' : 'Kirim permintaan'),
              ),
            ],
          ),
        );
      },
    );

    if (shouldDelete != true) {
      reasonController.dispose();
      return;
    }

    var requested = false;
    try {
      requested = await _repository.deleteProduct(
        product.id,
        reason: reasonController.text.trim(),
      );
      if (!requested) await _loadProducts();
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      return;
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
      return;
    } finally {
      reasonController.dispose();
    }

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          requested
              ? 'Permintaan hapus dikirim. Barang menunggu persetujuan owner.'
              : 'Barang berhasil dihapus.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = _filteredProducts;

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: const Text('Barang'),
        centerTitle: false,
        backgroundColor: _backgroundColor,
        foregroundColor: _textColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (ApiClient.isOwner)
            IconButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (context) => const ChangeRequestsPage(),
                ),
              ),
              icon: const Icon(Icons.fact_check_outlined),
              tooltip: 'Persetujuan barang',
            ),
          IconButton(
            onPressed: _isLoading ? null : _openStockIn,
            icon: const Icon(Icons.move_to_inbox_outlined),
            tooltip: ApiClient.isOwner ? 'Stok masuk' : 'Ajukan stok',
          ),
          IconButton(
            onPressed: _scanProduct,
            icon: const Icon(Icons.qr_code_scanner_outlined),
            tooltip: 'Scan barcode',
          ),
          IconButton.filledTonal(
            onPressed: () => _openAddProduct(),
            icon: const Icon(Icons.add),
            tooltip: ApiClient.isOwner
                ? 'Tambah barang'
                : 'Ajukan barang dan stok',
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadProducts,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: 'Cari nama atau barcode',
                  prefixIcon: const Icon(Icons.search_outlined),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isLoading ? null : _openStockIn,
                      icon: const Icon(Icons.move_to_inbox_outlined),
                      label: Text(
                        ApiClient.isOwner
                            ? 'Stok Masuk'
                            : 'Ajukan Barang & Stok',
                      ),
                    ),
                  ),
                  if (ApiClient.isOwner) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (context) => const ChangeRequestsPage(),
                          ),
                        ),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Permintaan'),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories.map((category) {
                    final isSelected = category == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() {
                            _selectedCategory = category;
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (!_isLoading && _errorMessage == null) ...[
                const SizedBox(height: 12),
                if (ApiClient.isOwner)
                  _InventoryStockCard(
                    modal: _trackedStockModal,
                    quantity: _trackedStockQuantity,
                  ),
              ],
              const SizedBox(height: 16),
              if (_isLoading)
                const _LoadingProductsCard()
              else if (_errorMessage != null)
                _ErrorProductsCard(
                  message: 'Gagal memuat barang',
                  detail: _errorMessage!,
                  onRetry: _loadProducts,
                )
              else if (_products.isEmpty)
                _EmptyProductsCard(
                  message: 'Belum ada barang',
                  onAddProduct: () => _openAddProduct(),
                  showAddButton: true,
                )
              else if (products.isEmpty)
                _EmptyProductsCard(
                  message: 'Barang tidak ditemukan',
                  onAddProduct: () => _openAddProduct(),
                  showAddButton: true,
                )
              else
                ...products.map(
                  (product) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ProductCard(
                      product: product,
                      onTap: () => _openEditProduct(product),
                      onDelete: () => _confirmDelete(product),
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

class _InventoryStockCard extends StatelessWidget {
  const _InventoryStockCard({required this.modal, required this.quantity});

  final int modal;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _ProductsPageState._primaryColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: _ProductsPageState._primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Modal Stok Tersimpan',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _ProductsPageState._textColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$quantity unit barang aktif',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _ProductsPageState._mutedColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRupiah(modal),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _ProductsPageState._textColor,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _StockInDraft {
  const _StockInDraft({
    required this.product,
    required this.quantity,
    required this.costPrice,
    required this.reason,
  });

  final Product product;
  final int quantity;
  final int? costPrice;
  final String? reason;
}

class _StockInDialog extends StatefulWidget {
  const _StockInDialog({required this.products, required this.isOwner});

  final List<Product> products;
  final bool isOwner;

  @override
  State<_StockInDialog> createState() => _StockInDialogState();
}

class _StockInDialogState extends State<_StockInDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController(text: '1');
  final _costController = TextEditingController();
  final _reasonController = TextEditingController();
  late String _productId = widget.products.first.id;

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final product = widget.products.firstWhere((item) => item.id == _productId);
    Navigator.of(context).pop(
      _StockInDraft(
        product: product,
        quantity: parseIntValue(_quantityController.text),
        costPrice: widget.isOwner ? parseIntValue(_costController.text) : null,
        reason: widget.isOwner ? null : _reasonController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Stok Masuk'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _productId,
              decoration: const InputDecoration(labelText: 'Barang'),
              items: widget.products
                  .map(
                    (product) => DropdownMenuItem(
                      value: product.id,
                      child: Text(
                        '${product.name} (${product.stock} ${product.unit})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _productId = value ?? _productId),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _quantityController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Jumlah datang'),
              validator: (value) => parseIntValue(value) <= 0
                  ? 'Jumlah harus lebih dari nol.'
                  : null,
            ),
            if (widget.isOwner) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _costController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Harga modal terbaru per unit',
                  prefixText: 'Rp ',
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Harga modal wajib diisi owner.'
                    : null,
              ),
            ],
            if (!widget.isOwner) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _reasonController,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Alasan permintaan wajib',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Alasan wajib diisi.'
                    : null,
              ),
              const Text('Stok baru bertambah setelah owner menyetujui.'),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.isOwner ? 'Catat Stok' : 'Ajukan ke Owner'),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onTap,
    required this.onDelete,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final stockColor = _stockColor(product.stock);
    final stockText = product.stock == 0
        ? 'Stok habis'
        : product.stock <= 3
        ? 'Stok menipis'
        : 'Stok: ${product.stock}';

    final cardColor = AppCardColors.forKey(product.name);
    return Material(
      color: cardColor.withValues(alpha: 0.24),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: cardColor.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  color: AppCardColors.ink,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: _ProductsPageState._textColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.category,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _ProductsPageState._mutedColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatRupiah(product.sellingPrice),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _ProductsPageState._textColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _SmallChip(label: stockText, color: stockColor),
                        if (product.barcode.isNotEmpty)
                          _SmallChip(
                            label: product.barcode,
                            color: _ProductsPageState._mutedColor,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'delete') {
                      onDelete?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        ApiClient.isOwner
                            ? 'Hapus Barang'
                            : 'Ajukan Hapus Barang',
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _EmptyProductsCard extends StatelessWidget {
  const _EmptyProductsCard({
    required this.message,
    required this.onAddProduct,
    required this.showAddButton,
  });

  final String message;
  final VoidCallback onAddProduct;
  final bool showAddButton;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            color: _ProductsPageState._mutedColor,
            size: 34,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _ProductsPageState._textColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (showAddButton) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAddProduct,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Barang'),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingProductsCard extends StatelessWidget {
  const _LoadingProductsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}

class _ErrorProductsCard extends StatelessWidget {
  const _ErrorProductsCard({
    required this.message,
    required this.detail,
    required this.onRetry,
  });

  final String message;
  final String detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: _ProductsPageState._dangerColor,
            size: 34,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: _ProductsPageState._textColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _ProductsPageState._mutedColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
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

Color _stockColor(int stock) {
  if (stock == 0) {
    return _ProductsPageState._dangerColor;
  }

  if (stock <= 3) {
    return _ProductsPageState._warningColor;
  }

  return _ProductsPageState._successColor;
}

String formatRupiah(int value) {
  final isNegative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final positionFromEnd = digits.length - i;
    buffer.write(digits[i]);
    if (positionFromEnd > 1 && positionFromEnd % 3 == 1) {
      buffer.write('.');
    }
  }

  return '${isNegative ? '-' : ''}Rp ${buffer.toString()}';
}
