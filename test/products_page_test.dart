import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/products/data/product.dart';
import 'package:qq_jaya_cell/features/products/presentation/products_page.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  test('product update payload preserves hidden inventory metadata', () {
    final original = Product.fromJson({
      'id': 'inactive-untracked',
      'name': 'Old name',
      'category': 'Barang',
      'cost_price': 10000,
      'selling_price': 15000,
      'stock_quantity': 4,
      'track_stock': 0,
      'minimum_stock': 8,
      'qr_code': 'QR-KEEP-ME',
      'is_active': 0,
    });

    final payload = original.copyWith(name: 'Updated name').toApiPayload();

    expect(payload['track_stock'], isFalse);
    expect(payload['minimum_stock'], 8);
    expect(payload['qr_code'], 'QR-KEEP-ME');
    expect(payload['is_active'], isFalse);
  });

  testWidgets('shows modal value for active tracked stock on Barang page', (
    tester,
  ) async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _ProductsAdapter();
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: ProductsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Modal Stok Tersimpan'), findsOneWidget);
    expect(find.text('5 unit barang aktif'), findsOneWidget);
    expect(find.text('Rp 95.000'), findsOneWidget);
    expect(find.text('Barang Nonaktif'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee cannot see product modal and can request deletion', (
    tester,
  ) async {
    ApiClient.setBearerToken(
      'employee-test-token',
      role: 'employee',
      userId: 'test-employee',
      ownerId: 'test-owner',
    );
    addTearDown(() => ApiClient.setBearerToken(null));
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _ProductsAdapter();
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: ProductsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Modal Stok Tersimpan'), findsNothing);
    expect(find.text('Rp 95.000'), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsWidgets);
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    expect(find.text('Ajukan Hapus Barang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ProductsAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'products': [
            {
              'id': 'active-product',
              'name': 'Barang Aktif',
              'category': 'Barang',
              'cost_price': 10000,
              'selling_price': 13000,
              'stock_quantity': 2,
              'track_stock': 1,
              'is_active': 1,
            },
            {
              'id': 'active-sparepart',
              'name': 'Sparepart Aktif',
              'category': 'Sparepart',
              'cost_price': 25000,
              'selling_price': 30000,
              'stock_quantity': 3,
              'track_stock': 1,
              'is_active': 1,
            },
            {
              'id': 'inactive-product',
              'name': 'Barang Nonaktif',
              'category': 'Barang',
              'cost_price': 100000,
              'selling_price': 200000,
              'stock_quantity': 5,
              'track_stock': 1,
              'is_active': 0,
            },
            {
              'id': 'untracked-product',
              'name': 'Barang Tanpa Stok',
              'category': 'Barang',
              'cost_price': 10000,
              'selling_price': 90000,
              'stock_quantity': 10,
              'track_stock': 0,
              'is_active': 1,
            },
          ],
        },
      }),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
