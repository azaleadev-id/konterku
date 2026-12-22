import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../products/data/product.dart';
import '../../products/data/product_api_repository.dart';
import '../../sales/data/sale_api_repository.dart';

class VoucherRepository {
  const VoucherRepository();

  static const category = 'Voucher';
  static const _uuid = Uuid();
  static const _productRepository = ProductApiRepository();
  static const _saleRepository = SaleApiRepository();

  VoucherSerialDraft createSerialDraft(String barcode) {
    return VoucherSerialDraft(id: _uuid.v4(), barcode: barcode.trim());
  }

  Future<List<VoucherItem>> fetchVouchers() async {
    final products = await _productRepository.fetchProducts();
    return products
        .where((product) => product.category == category)
        .map(VoucherItem.fromProduct)
        .toList();
  }

  Future<List<VoucherGroup>> fetchVoucherGroups() async {
    return groupVoucherItems(await fetchVouchers());
  }

  Future<VoucherSaveResult> createVoucher({
    required String provider,
    required String voucherName,
    required String packageName,
    required String code,
    required int costPrice,
    required int sellingPrice,
    required int quantity,
    String? reason,
  }) async {
    final productName = _composeName(provider, voucherName, packageName);
    final product = Product(
      id: '',
      name: productName,
      barcode: code,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      stock: quantity,
      category: category,
    );
    if (!ApiClient.isOwner) {
      await _productRepository.requestProduct(
        product,
        reason: _requiredReason(reason),
      );
      return const VoucherSaveResult.pending();
    }
    return VoucherSaveResult.created([
      VoucherItem.fromProduct(await _productRepository.createProduct(product)),
    ]);
  }

  Future<VoucherSaveResult> createVoucherBatch({
    required String provider,
    required String voucherName,
    required String packageName,
    required int costPrice,
    required int sellingPrice,
    required List<VoucherSerialDraft> barcodes,
    String? reason,
  }) async {
    final name = _composeName(provider, voucherName, packageName);
    final items = [
      for (final serial in barcodes)
        {'id': serial.id, 'barcode': serial.barcode},
    ];
    if (!ApiClient.isOwner) {
      await _productRepository.requestVoucherBatch(
        name: name,
        sellingPrice: sellingPrice,
        items: items,
        reason: _requiredReason(reason),
      );
      return const VoucherSaveResult.pending();
    }
    final products = await _productRepository.createVoucherBatch(
      name: name,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      items: items,
    );
    return VoucherSaveResult.created(
      products.map(VoucherItem.fromProduct).toList(),
    );
  }

  Future<VoucherSaveResult> updateVoucher({
    required VoucherItem voucher,
    required String provider,
    required String voucherName,
    required String packageName,
    required String code,
    required int costPrice,
    required int sellingPrice,
    String? reason,
  }) async {
    final product = voucher.product.copyWith(
      name: _composeName(provider, voucherName, packageName),
      barcode: code.trim(),
      costPrice: costPrice,
      sellingPrice: sellingPrice,
    );
    final updated = await _productRepository.updateProduct(
      product,
      reason: ApiClient.isOwner ? null : _requiredReason(reason),
    );
    return ApiClient.isOwner
        ? VoucherSaveResult.created([VoucherItem.fromProduct(updated)])
        : const VoucherSaveResult.pending();
  }

  Future<void> deleteVoucher(VoucherItem voucher) {
    return _productRepository.deleteProduct(voucher.id);
  }

  Future<SaleSaveResult> sellVoucher({
    required VoucherItem voucher,
    required int quantity,
    required int sellingPrice,
  }) {
    return _saleRepository.createProductSale(
      product: voucher.product,
      quantity: quantity,
      sellingPrice: sellingPrice,
    );
  }

  static String _composeName(String provider, String name, String packageName) {
    return [
      provider.trim(),
      name.trim(),
      packageName.trim(),
    ].where((part) => part.isNotEmpty).join(' - ');
  }

  static String _requiredReason(String? reason) {
    final value = reason?.trim() ?? '';
    if (value.isEmpty || value.length > 500) {
      throw const ApiException(
        'Alasan pengajuan wajib diisi (maksimal 500 karakter).',
      );
    }
    return value;
  }
}

class VoucherSaveResult {
  const VoucherSaveResult.created(this.vouchers) : pendingApproval = false;

  const VoucherSaveResult.pending()
    : vouchers = const [],
      pendingApproval = true;

  final List<VoucherItem> vouchers;
  final bool pendingApproval;
}

class VoucherItem {
  const VoucherItem({
    required this.product,
    required this.provider,
    required this.name,
    required this.packageName,
  });

  final Product product;
  final String provider;
  final String name;
  final String packageName;

  String get id => product.id;
  String get code => product.barcode;
  int get costPrice => product.costPrice;
  int get sellingPrice => product.sellingPrice;
  int get stock => product.stock;
  int get profitPerUnit => product.profitPerUnit;
  String get displayName => [
    provider,
    name,
    packageName,
  ].where((part) => part.trim().isNotEmpty).join(' - ');

  factory VoucherItem.fromProduct(Product product) {
    final parts = product.name.split(' - ');
    return VoucherItem(
      product: product,
      provider: parts.isNotEmpty ? parts[0] : '',
      name: parts.length > 1 ? parts[1] : product.name,
      packageName: parts.length > 2 ? parts.sublist(2).join(' - ') : '',
    );
  }

  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return true;
    }
    return displayName.toLowerCase().contains(normalized) ||
        code.toLowerCase().contains(normalized);
  }
}

class VoucherSerialDraft {
  const VoucherSerialDraft({required this.id, required this.barcode});

  final String id;
  final String barcode;
}

class VoucherGroup {
  const VoucherGroup(this.items);

  final List<VoucherItem> items;

  VoucherItem get first => items.first;
  String get displayName => first.displayName;
  int get costPrice => first.costPrice;
  int get sellingPrice => first.sellingPrice;
  int get stock => items.fold(0, (total, item) => total + item.stock);
  int get profitPerUnit => sellingPrice - costPrice;
  List<VoucherItem> get availableItems =>
      items.where((item) => item.stock > 0).toList();

  bool matchesQuery(String query) {
    return items.any((item) => item.matchesQuery(query));
  }
}

List<VoucherGroup> groupVoucherItems(List<VoucherItem> vouchers) {
  final groups = <String, List<VoucherItem>>{};
  for (final voucher in vouchers) {
    final key = [
      voucher.displayName,
      voucher.costPrice,
      voucher.sellingPrice,
    ].join('\u0000');
    groups.putIfAbsent(key, () => []).add(voucher);
  }
  final result = groups.values.map(VoucherGroup.new).toList()
    ..sort((a, b) => a.displayName.compareTo(b.displayName));
  return result;
}
