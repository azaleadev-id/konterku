import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import 'product.dart';

class ProductApiRepository {
  const ProductApiRepository();

  static const _uuid = Uuid();

  Future<bool> stockIn({
    required Product product,
    required int quantity,
    int? costPrice,
    String? reason,
  }) async {
    final response = await ApiClient.postJson(
      '/api/stock/in',
      data: {
        'id': _uuid.v4(),
        'product_id': product.id,
        'quantity': quantity,
        if (ApiClient.isOwner && costPrice != null) 'cost_price': costPrice,
        if (!ApiClient.isOwner && reason != null) 'reason': reason,
      },
    );
    final data = response['data'];
    return data is Map<String, dynamic> && data['request_id'] != null;
  }

  Future<List<Product>> fetchProducts({bool activeOnly = false}) async {
    final response = await ApiClient.getJson(
      '/api/products${activeOnly ? '?active=1' : ''}',
    );
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Response products tidak valid.');
    }

    final products = data['products'];
    if (products is! List) {
      throw const ApiException('Data products tidak valid.');
    }

    return products
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
  }

  Future<Product> createProduct(Product product) async {
    final response = await ApiClient.postJson(
      '/api/products',
      data: product.toApiPayload(includeCostPrice: ApiClient.isOwner),
    );
    return _productFromResponse(response);
  }

  Future<void> requestProduct(Product product, {required String reason}) async {
    await ApiClient.postJson(
      '/api/products',
      data: {
        ...product.toApiPayload(includeCostPrice: false),
        'reason': reason,
      },
    );
  }

  Future<List<Product>> createVoucherBatch({
    required String name,
    required int costPrice,
    required int sellingPrice,
    required List<Map<String, String>> items,
  }) async {
    final response = await ApiClient.postJson(
      '/api/vouchers/batch',
      data: {
        'name': name,
        if (ApiClient.isOwner) 'cost_price': costPrice,
        'selling_price': sellingPrice,
        'items': items,
      },
    );
    final data = response['data'];
    if (data is! Map<String, dynamic> || data['products'] is! List) {
      throw const ApiException('Data voucher tersimpan tidak valid.');
    }

    return (data['products'] as List)
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
  }

  Future<void> requestVoucherBatch({
    required String name,
    required int sellingPrice,
    required List<Map<String, String>> items,
    required String reason,
  }) async {
    final response = await ApiClient.postJson(
      '/api/vouchers/batch',
      data: {
        'name': name,
        'selling_price': sellingPrice,
        'items': items,
        'reason': reason,
      },
    );
    final data = response['data'];
    final requestIds = data is Map<String, dynamic>
        ? data['request_ids']
        : null;
    if (requestIds is! List ||
        requestIds.length != items.length ||
        requestIds.any((id) => id is! String || id.trim().isEmpty)) {
      throw const ApiException('Response pengajuan voucher tidak valid.');
    }
  }

  Future<Product> updateProduct(Product product, {String? reason}) async {
    final response = await ApiClient.putJson(
      '/api/products/${product.id}',
      data: {
        ...product.toApiPayload(includeCostPrice: ApiClient.isOwner),
        if (!ApiClient.isOwner && reason != null) 'reason': reason,
      },
    );
    final data = response['data'];
    if (data is Map<String, dynamic> && data['request_id'] != null) {
      return product;
    }
    return _productFromResponse(response);
  }

  Future<bool> deleteProduct(String id, {String? reason}) async {
    final response = await ApiClient.deleteJson(
      '/api/products/$id',
      data: !ApiClient.isOwner && reason != null ? {'reason': reason} : null,
    );
    final data = response['data'];
    return data is Map<String, dynamic> && data['request_id'] != null;
  }

  Product _productFromResponse(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Response product tidak valid.');
    }

    final product = data['product'];
    if (product is! Map<String, dynamic>) {
      throw const ApiException('Data product tidak valid.');
    }

    return Product.fromJson(product);
  }
}
