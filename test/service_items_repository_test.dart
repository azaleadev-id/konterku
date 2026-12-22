import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/products/data/product.dart';
import 'package:qq_jaya_cell/features/services/data/service_repository.dart';
import 'package:qq_jaya_cell/features/services/presentation/service_item_picker_sheet.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  test('Sparepart cost reduces service profit, not customer invoice', () {
    final detail = ServiceDetail.fromJson({
      'service': {
        'id': 'service-id',
        'service_number': 'SV-001',
        'device_name': 'Samsung A54',
        'service_name': 'Ganti layar',
        'service_price': 100000,
        'parts_cost': 0,
        'delivery_cost': 0,
        'items_total': 25000,
        'items_profit': -5000,
        'total_paid': 0,
        'service_status': 'working',
        'received_at': '2026-11-22 00:00:00',
      },
      'items': [
        {
          'id': 'sparepart-item',
          'product_id': 'sparepart-id',
          'product_name': 'Casing',
          'product_category': 'Sparepart',
          'quantity': 1,
          'unit_cost': 10000,
          'unit_price': 0,
          'line_cost': 10000,
          'line_total': 0,
          'line_profit': -10000,
        },
        {
          'id': 'retail-item',
          'product_id': 'retail-id',
          'product_name': 'Pelindung Layar',
          'product_category': 'Barang',
          'quantity': 1,
          'unit_cost': 20000,
          'unit_price': 25000,
          'line_cost': 20000,
          'line_total': 25000,
          'line_profit': 5000,
        },
      ],
      'payments': [],
    });

    expect(detail.service.invoiceTotal, 125000);
    expect(detail.service.profit, 95000);
    expect(detail.customerReceiptItems.map((item) => item.productName), [
      'Pelindung Layar',
    ]);
  });

  testWidgets('Sparepart stock can be selected for a service', (tester) async {
    final product = Product(
      id: 'sparepart-id',
      name: 'Casing',
      barcode: 'CASE-1',
      costPrice: 20000,
      sellingPrice: 25000,
      stock: 2,
      category: 'Sparepart',
    );
    List<ServiceItemDraft>? selectedItems;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedItems =
                    await showModalBottomSheet<List<ServiceItemDraft>>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          ServiceItemPickerSheet(products: [product]),
                    );
              },
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    expect(find.text('Sparepart · Modal Rp 20.000 · Stok 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Tambah'));
    await tester.pumpAndSettle();
    expect(find.text('1 dipilih · Tambahan tagihan Rp 0'), findsOneWidget);
    await tester.tap(find.text('Tambahkan ke Servis'));
    await tester.pumpAndSettle();

    expect(selectedItems, hasLength(1));
    expect(selectedItems!.single.productId, 'sparepart-id');
  });

  test('adds product items through the saved service endpoint', () async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    final adapter = _ServiceItemsAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    final detail = await const ServiceRepository().addItems(
      serviceId: 'service-id',
      items: const [
        ServiceItemDraft(id: 'item-id', productId: 'product-id', quantity: 2),
      ],
    );

    final post = adapter.requests.singleWhere(
      (request) => request.method == 'POST',
    );
    expect(post.path, '/api/services/service-id/items');
    expect(detail.items.single.productName, 'Casing');
    expect(detail.service.invoiceTotal, 150000);
    expect(adapter.requestBody?['items'], [
      {'id': 'item-id', 'product_id': 'product-id', 'quantity': 2},
    ]);
  });

  test(
    'creates a service with selected spareparts and a stable service id',
    () async {
      final originalAdapter = ApiClient.instance.httpClientAdapter;
      final adapter = _ServiceItemsAdapter();
      ApiClient.instance.httpClientAdapter = adapter;
      addTearDown(() {
        ApiClient.instance.httpClientAdapter = originalAdapter;
      });

      await const ServiceRepository().createService(
        id: 'stable-service-id',
        deviceName: 'Samsung A54',
        serviceName: 'Ganti layar',
        servicePrice: 100000,
        partsCost: 0,
        deliveryCost: 0,
        customerName: '',
        warrantyValue: null,
        warrantyUnit: null,
        initialPayment: ServiceInitialPayment.unpaid,
        downPayment: 0,
        items: const [
          ServiceItemDraft(
            id: 'sparepart-item-id',
            productId: 'sparepart-id',
            quantity: 2,
          ),
        ],
      );

      final post = adapter.requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(post.path, '/api/services');
      expect(adapter.requestBody?['id'], 'stable-service-id');
      expect(adapter.requestBody?['service_price'], 100000);
      expect(adapter.requestBody?['items'], [
        {
          'id': 'sparepart-item-id',
          'product_id': 'sparepart-id',
          'quantity': 2,
        },
      ]);
    },
  );
}

class _ServiceItemsAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Map<String, dynamic>? requestBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.method == 'POST') {
      final data = options.data;
      if (data is Map<String, dynamic>) {
        requestBody = data;
      } else if (data is String) {
        requestBody = jsonDecode(data) as Map<String, dynamic>;
      }
    }

    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'service': {
            'id': 'service-id',
            'service_number': 'SV-001',
            'device_name': 'Samsung A54',
            'service_name': 'Ganti layar',
            'service_price': 100000,
            'items_total': 50000,
            'items_profit': 10000,
            'parts_cost': 20000,
            'delivery_cost': 10000,
            'total_paid': 0,
            'service_status': 'working',
            'received_at': '2026-11-22 00:00:00',
          },
          'items': [
            {
              'id': 'item-id',
              'product_id': 'product-id',
              'product_name': 'Casing',
              'product_category': 'Barang',
              'quantity': 2,
              'unit_cost': 20000,
              'unit_price': 25000,
              'line_cost': 40000,
              'line_total': 50000,
              'line_profit': 10000,
            },
          ],
          'payments': [],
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
