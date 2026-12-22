import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/products/data/product.dart';
import 'package:qq_jaya_cell/features/products/data/product_api_repository.dart';

void main() {
  test('employee stock and delete actions submit approval requests', () async {
    ApiClient.setBearerToken(
      'employee-test-token',
      role: 'employee',
      userId: 'test-employee',
      ownerId: 'test-owner',
    );
    final adapter = _RequestAdapter();
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.setBearerToken(null);
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    const product = Product(
      id: 'product-1',
      name: 'Kabel USB',
      barcode: '',
      costPrice: 12000,
      sellingPrice: 20000,
      stock: 4,
      category: 'Sparepart',
    );
    const repository = ProductApiRepository();

    final stockRequested = await repository.stockIn(
      product: product,
      quantity: 3,
      reason: 'Barang baru datang dari pemasok',
    );
    expect(stockRequested, isTrue);
    expect(adapter.lastPath, '/api/stock/in');
    expect(adapter.lastData['quantity'], 3);
    expect(adapter.lastData['reason'], 'Barang baru datang dari pemasok');
    expect(adapter.lastData.containsKey('cost_price'), isFalse);

    final deleteRequested = await repository.deleteProduct(
      product.id,
      reason: 'Barang sudah tidak dijual',
    );
    expect(deleteRequested, isTrue);
    expect(adapter.lastPath, '/api/products/product-1');
    expect(adapter.lastData['reason'], 'Barang sudah tidak dijual');
  });
}

class _RequestAdapter implements HttpClientAdapter {
  String? lastPath;
  Map<String, dynamic> lastData = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/') {
      return _response(200, {'success': true, 'data': {}});
    }
    lastPath = options.path;
    lastData = Map<String, dynamic>.from(options.data as Map? ?? const {});
    return _response(202, {
      'success': true,
      'message': 'Permintaan menunggu persetujuan owner.',
      'data': {'request_id': 'request-1'},
    });
  }

  ResponseBody _response(int status, Map<String, dynamic> body) {
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
