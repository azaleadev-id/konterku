import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/products/presentation/product_form_page.dart';
import 'package:qq_jaya_cell/features/services/presentation/service_form_page.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  testWidgets('service form builds without widget errors', (tester) async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _PresetAdapter();
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: ServiceFormPage()));
    await tester.pumpAndSettle();

    expect(find.text('Modal Sparepart (opsional)'), findsOneWidget);
    expect(find.text('Ongkir Sparepart'), findsOneWidget);
    final partsCostField = tester.widget<TextFormField>(
      find.byType(TextFormField).at(3),
    );
    expect(partsCostField.validator?.call(''), isNull);
    await tester.enterText(find.byType(TextFormField).first, 'samsung');
    await tester.pumpAndSettle();

    expect(find.text('Samsung A54'), findsOneWidget);
    await tester.tap(find.text('Samsung A54'));
    await tester.pumpAndSettle();

    final deviceField = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );
    expect(deviceField.controller?.text, 'Samsung A54');

    await tester.enterText(find.byType(TextFormField).at(2), '100000');
    await tester.enterText(find.byType(TextFormField).at(4), '25000');
    await tester.pump();
    await tester.ensureVisible(find.text('Total Tagihan'));
    await tester.pumpAndSettle();

    expect(find.text('Rp 100.000'), findsOneWidget);
    expect(find.text('Rp 125.000'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('spareparts can be selected from the modal cost field', (
    tester,
  ) async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _PresetAdapter();
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: ServiceFormPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pilih sparepart dari stok'));
    await tester.pumpAndSettle();

    expect(find.text('Casing'), findsOneWidget);
    await tester.tap(find.byTooltip('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambahkan ke Servis'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 unit dipilih'), findsOneWidget);
    expect(find.textContaining('Modal stok Rp 20.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('product form offers the Sparepart category', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ProductFormPage()));

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();

    expect(find.text('Sparepart'), findsOneWidget);
  });
}

class _PresetAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.path.startsWith('/api/products')
        ? {
            'products': [
              {
                'id': 'sparepart-id',
                'name': 'Casing',
                'barcode': 'CASE-1',
                'cost_price': 20000,
                'selling_price': 25000,
                'stock_quantity': 2,
                'category': 'Sparepart',
                'track_stock': true,
              },
            ],
          }
        : {
            'presets': [
              {
                'device_name': 'Samsung A54',
                'service_name': 'Ganti layar',
                'service_price': 125000,
                'parts_cost': 40000,
              },
            ],
          };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
