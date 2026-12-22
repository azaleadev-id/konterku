import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/formatters.dart';
import '../../products/data/product.dart';
import '../data/service_repository.dart';

class ServiceItemPickerSheet extends StatefulWidget {
  const ServiceItemPickerSheet({
    super.key,
    required this.products,
    this.initialQuantities = const {},
    this.allowEmptySelection = false,
  });

  final List<Product> products;
  final Map<String, int> initialQuantities;
  final bool allowEmptySelection;

  @override
  State<ServiceItemPickerSheet> createState() => _ServiceItemPickerSheetState();
}

class _ServiceItemPickerSheetState extends State<ServiceItemPickerSheet> {
  static const _uuid = Uuid();

  final _searchController = TextEditingController();
  final Map<String, int> _quantities = {};

  @override
  void initState() {
    super.initState();
    _quantities.addAll(widget.initialQuantities);
  }

  List<Product> get _filteredProducts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.products;
    }
    return widget.products.where((product) {
      return product.name.toLowerCase().contains(query) ||
          product.barcode.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query);
    }).toList();
  }

  int get _selectedCount =>
      _quantities.values.fold(0, (total, quantity) => total + quantity);

  int get _total => widget.products.fold(
    0,
    (total, product) =>
        total +
        (product.category.trim().toLowerCase() == 'sparepart'
                ? 0
                : product.sellingPrice) *
            (_quantities[product.id] ?? 0),
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _changeQuantity(Product product, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _quantities.remove(product.id);
      } else {
        _quantities[product.id] = quantity;
      }
    });
  }

  void _submit() {
    Navigator.of(context).pop([
      for (final product in widget.products)
        if ((_quantities[product.id] ?? 0) > 0)
          ServiceItemDraft(
            id: _uuid.v4(),
            productId: product.id,
            quantity: _quantities[product.id]!,
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final products = _filteredProducts;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tambah Barang/Sparepart ke Servis',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Cari nama, kategori, atau barcode',
                  prefixIcon: Icon(Icons.search_outlined),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: products.isEmpty
                    ? const Center(child: Text('Barang tidak ditemukan.'))
                    : ListView.separated(
                        itemCount: products.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final product = products[index];
                          final quantity = _quantities[product.id] ?? 0;
                          final isOutOfStock =
                              product.trackStock && product.stock <= quantity;
                          final isSparepart =
                              product.category.trim().toLowerCase() ==
                              'sparepart';
                          final priceLabel = isSparepart && ApiClient.isOwner
                              ? 'Modal ${formatRupiah(product.costPrice)}'
                              : formatRupiah(product.sellingPrice);
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${product.category} · $priceLabel'
                              ' · ${product.trackStock ? 'Stok ${product.stock}' : 'Stok tidak dibatasi'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: quantity == 0
                                      ? null
                                      : () => _changeQuantity(
                                          product,
                                          quantity - 1,
                                        ),
                                  icon: const Icon(Icons.remove_circle_outline),
                                  tooltip: 'Kurangi',
                                ),
                                SizedBox(
                                  width: 24,
                                  child: Text(
                                    '$quantity',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                IconButton(
                                  onPressed: isOutOfStock
                                      ? null
                                      : () => _changeQuantity(
                                          product,
                                          quantity + 1,
                                        ),
                                  icon: const Icon(Icons.add_circle_outline),
                                  tooltip: 'Tambah',
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 8),
              Text(
                '$_selectedCount dipilih · Tambahan tagihan ${formatRupiah(_total)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _selectedCount == 0 && !widget.allowEmptySelection
                    ? null
                    : _submit,
                child: const Text('Tambahkan ke Servis'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
