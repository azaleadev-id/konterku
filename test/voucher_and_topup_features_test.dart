import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/history/data/history_repository.dart';
import 'package:qq_jaya_cell/features/products/data/product.dart';
import 'package:qq_jaya_cell/features/products/data/product_api_repository.dart';
import 'package:qq_jaya_cell/features/recaps/data/recap_repository.dart';
import 'package:qq_jaya_cell/features/sales/data/sale_api_repository.dart';
import 'package:qq_jaya_cell/features/topups/data/topup_repository.dart';
import 'package:qq_jaya_cell/features/topups/presentation/topups_page.dart';
import 'package:qq_jaya_cell/features/vouchers/data/voucher_repository.dart';
import 'package:qq_jaya_cell/features/vouchers/presentation/vouchers_page.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  test('voucher stock groups serials under the same type', () {
    final vouchers = [
      VoucherItem.fromProduct(_product(id: 'one', barcode: 'CODE-1')),
      VoucherItem.fromProduct(_product(id: 'two', barcode: 'CODE-2')),
    ];

    final groups = groupVoucherItems(vouchers);

    expect(groups, hasLength(1));
    expect(groups.single.displayName, 'Telkomsel - Data - 10GB');
    expect(groups.single.stock, 2);
    expect(groups.single.items.map((item) => item.code), ['CODE-1', 'CODE-2']);
  });

  test(
    'voucher batch request preserves IDs and serial barcode values',
    () async {
      final originalAdapter = ApiClient.instance.httpClientAdapter;
      final adapter = _VoucherBatchAdapter();
      ApiClient.instance.httpClientAdapter = adapter;
      addTearDown(() {
        ApiClient.instance.httpClientAdapter = originalAdapter;
      });

      final products = await const ProductApiRepository().createVoucherBatch(
        name: 'Telkomsel - Data - 10GB',
        costPrice: 20000,
        sellingPrice: 25000,
        items: const [
          {'id': 'voucher-1', 'barcode': 'CODE-1'},
          {'id': 'voucher-2', 'barcode': 'CODE-2'},
        ],
      );

      final post = adapter.requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(post.path, '/api/vouchers/batch');
      expect(products.map((product) => product.barcode), ['CODE-1', 'CODE-2']);
      expect(adapter.requestBody?['items'], [
        {'id': 'voucher-1', 'barcode': 'CODE-1'},
        {'id': 'voucher-2', 'barcode': 'CODE-2'},
      ]);
    },
  );

  testWidgets('employee single voucher is submitted for owner approval', (
    tester,
  ) async {
    ApiClient.setBearerToken(
      'employee-token',
      role: 'employee',
      userId: 'employee-id',
      ownerId: 'owner-id',
    );
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    final adapter = _VoucherEmployeeRequestAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: VouchersPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();

    expect(find.text('Alasan pengajuan'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'Data');
    await tester.enterText(fields.at(2), '10GB');
    await tester.enterText(fields.at(4), '25000');
    await tester.enterText(fields.at(6), 'Stok voucher untuk pelanggan.');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(adapter.lastPostPath, '/api/products');
    expect(adapter.lastPostBody?['reason'], 'Stok voucher untuk pelanggan.');
    expect(find.text('Pengajuan voucher dikirim ke owner.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('employee voucher barcode batch waits for owner approval', (
    tester,
  ) async {
    ApiClient.setBearerToken(
      'employee-token',
      role: 'employee',
      userId: 'employee-id',
      ownerId: 'owner-id',
    );
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    final adapter = _VoucherEmployeeRequestAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: VouchersPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton).first);
    await tester.pumpAndSettle();
    expect(find.text('Alasan pengajuan'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'Data');
    await tester.enterText(fields.at(2), '10GB');
    await tester.enterText(fields.at(3), 'SERIAL-1');
    await tester.tap(find.byTooltip('Tambah barcode'));
    await tester.pumpAndSettle();
    final batchFields = find.byType(TextFormField);
    await tester.enterText(batchFields.at(4), '25000');
    await tester.enterText(batchFields.at(5), 'Stok voucher untuk pelanggan.');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(adapter.lastPostPath, '/api/vouchers/batch');
    expect(adapter.lastPostBody?['reason'], 'Stok voucher untuk pelanggan.');
    expect(adapter.lastPostBody?['items'], hasLength(1));
    expect(find.text('Pengajuan voucher dikirim ke owner.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('editing a sold voucher preserves its zero stock', () async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    final adapter = _VoucherUpdateAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    final voucher = VoucherItem.fromProduct(
      const Product(
        id: 'voucher-sold',
        name: 'Telkomsel - Data - 10GB',
        barcode: 'OLD-CODE',
        costPrice: 20000,
        sellingPrice: 25000,
        stock: 0,
        category: 'Voucher',
      ),
    );

    await const VoucherRepository().updateVoucher(
      voucher: voucher,
      provider: 'Telkomsel',
      voucherName: 'Data',
      packageName: '12GB',
      code: 'NEW-CODE',
      costPrice: 21000,
      sellingPrice: 26000,
    );

    expect(adapter.request?.method, 'PUT');
    expect(adapter.request?.path, '/api/products/voucher-sold');
    expect(adapter.requestBody?['name'], 'Telkomsel - Data - 12GB');
    expect(adapter.requestBody?['barcode'], 'NEW-CODE');
    expect(adapter.requestBody?['stock_quantity'], 0);
  });

  test(
    'cart sale sends all lines in one request with the cart total',
    () async {
      final originalAdapter = ApiClient.instance.httpClientAdapter;
      final adapter = _SaleCartAdapter();
      ApiClient.instance.httpClientAdapter = adapter;
      addTearDown(() {
        ApiClient.instance.httpClientAdapter = originalAdapter;
      });

      final result = await const SaleApiRepository().createCartSale(
        items: const [
          SaleItemDraft.product(
            productId: 'item-1',
            quantity: 2,
            unitPrice: 100,
          ),
          SaleItemDraft.manual(
            productName: 'Kabel',
            quantity: 1,
            unitCost: 40,
            unitPrice: 60,
          ),
        ],
      );

      expect(result.itemCount, 2);
      expect(adapter.requestBody?['paid_amount'], 260);
      expect(adapter.requestBody?['items'], [
        {'product_id': 'item-1', 'quantity': 2, 'unit_price': 100},
        {
          'product_id': null,
          'product_name': 'Kabel',
          'unit_cost': 40,
          'quantity': 1,
          'unit_price': 60,
        },
      ]);
    },
  );

  test('DANA top-up is recorded as its own manual-sale category', () async {
    final sales = _RecordingSaleRepository();
    final result = await TopupRepository(saleRepository: sales)
        .createTransaction(
          type: TopupType.dana,
          phoneNumber: '08123456789',
          provider: 'DANA',
          itemName: '50000',
          costPrice: 50000,
          sellingPrice: 52000,
        );

    expect(result.transactionNumber, 'TRX-1');
    expect(sales.productName, 'Isi Saldo DANA 50000 - 08123456789');
    expect(sales.notes, contains('Jenis: Isi Saldo DANA'));
    expect(sales.notes, isNot(contains('Provider:')));
    final summary = SaleSummary.fromJson({
      'id': 'sale-id',
      'item_names': sales.productName,
      'item_categories': '',
    });
    expect(summary.category, HistoryCategory.dana);
  });

  test('PLN token sale records meter and optional token number', () async {
    final sales = _RecordingSaleRepository();
    await TopupRepository(saleRepository: sales).createTransaction(
      type: TopupType.tokenElectricity,
      phoneNumber: '12345678901',
      provider: 'PLN',
      itemName: '100000',
      costPrice: 100000,
      sellingPrice: 102000,
      tokenNumber: '12345678901234567890',
    );

    expect(sales.productName, 'Token Listrik PLN 100000 - 12345678901');
    expect(sales.notes, contains('ID Pelanggan/No. Meter: 12345678901'));
    expect(sales.notes, contains('Nomor Token: 12345678901234567890'));
    final summary = SaleSummary.fromJson({
      'id': 'sale-id',
      'item_names': sales.productName,
      'item_categories': '',
    });
    expect(summary.category, HistoryCategory.tokenElectricity);
  });

  testWidgets('PLN token action opens the meter and token form', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TopupsPage()));
    await tester.tap(find.text('Beli Token Listrik'));
    await tester.pumpAndSettle();

    expect(find.text('ID Pelanggan / No. Meter'), findsOneWidget);
    expect(find.text('Nomor Token (opsional)'), findsOneWidget);
    expect(find.text('Nominal Token Listrik'), findsOneWidget);
  });

  testWidgets('transfer and cash withdrawal show their amount as nominal', (
    tester,
  ) async {
    for (final (title, accountLabel) in [
      ('Transfer', 'Nomor rekening / akun tujuan'),
      ('Tarik Tunai', 'Nomor rekening / sumber dana'),
    ]) {
      await tester.pumpWidget(const MaterialApp(home: TopupsPage()));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      expect(find.text(accountLabel), findsOneWidget);
      expect(find.text('Jenis sumber/tujuan'), findsOneWidget);
      expect(find.text('Nominal'), findsAtLeastNWidgets(1));
      expect(find.text('Nama Paket'), findsNothing);

      await tester.enterText(find.byType(TextFormField).at(0), '08123456789');
      await tester.enterText(find.byType(TextFormField).at(2), '50000');
      await tester.enterText(find.byType(TextFormField).at(3), '45000');
      await tester.enterText(find.byType(TextFormField).at(4), '50000');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Konfirmasi & Simpan'));
      await tester.tap(find.text('Konfirmasi & Simpan'));
      await tester.pumpAndSettle();

      final confirmation = find.byType(AlertDialog);
      expect(
        find.descendant(of: confirmation, matching: find.text('Nominal')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: confirmation, matching: find.text('Paket')),
        findsNothing,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('employee can enter manual cost without seeing profit', (
    tester,
  ) async {
    ApiClient.setBearerToken(
      'employee-token',
      role: 'employee',
      userId: 'employee-id',
      ownerId: 'owner-id',
    );

    await tester.pumpWidget(
      const MaterialApp(home: TopupFormPage(type: TopupType.cashWithdrawal)),
    );

    expect(find.text('Modal'), findsAtLeastNWidgets(1));
    expect(find.text('Keuntungan'), findsNothing);
  });

  test('employee manual sale includes entered cost in request', () async {
    ApiClient.setBearerToken(
      'employee-token',
      role: 'employee',
      userId: 'employee-id',
      ownerId: 'owner-id',
    );
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    final adapter = _SaleCartAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await const SaleApiRepository().createManualSale(
      productName: 'Tarik Tunai Bank',
      quantity: 1,
      costPrice: 45000,
      sellingPrice: 50000,
    );

    expect(adapter.requestBody?['items'], [
      {
        'product_id': null,
        'product_name': 'Tarik Tunai Bank',
        'unit_cost': 45000,
        'quantity': 1,
        'unit_price': 50000,
      },
    ]);
  });

  test('sale history hides profit from employees and keeps it for owners', () {
    final sale = SaleSummary.fromJson({
      'id': 'sale-id',
      'transaction_number': 'TRX-1',
      'total_amount': 50000,
      'total_profit': 10000,
      'item_names': 'Kabel',
      'item_count': 1,
    });

    ApiClient.setBearerToken(
      'employee-token',
      role: 'employee',
      userId: 'employee-id',
      ownerId: 'owner-id',
    );
    final employeeItem = HistoryItem.sale(sale);
    expect(employeeItem.status, '1 item');

    ApiClient.setBearerToken(
      'owner-token',
      role: 'owner',
      userId: 'owner-id',
      ownerId: 'owner-id',
    );
    final ownerItem = HistoryItem.sale(sale);
    expect(ownerItem.status, 'Untung Rp 10.000');
  });

  test('recap parses DANA totals with the other categories', () {
    final breakdown = RecapBreakdown.fromJson({
      'products': {'modal': '10000'},
      'services': {'modal': '70000'},
      'phones': {'modal': '20000'},
      'vouchers': {'modal': '3000'},
      'pulsa': {'modal': '1000'},
      'data_packages': {'modal': '2000'},
      'dana': {
        'transactions': 2,
        'quantity': 2,
        'omzet': '104000',
        'modal': '100000',
        'profit': '4000',
      },
      'token_electricity': {
        'transactions': 1,
        'quantity': 1,
        'omzet': '102000',
        'modal': '100000',
        'profit': '2000',
      },
      'transfer': {
        'transactions': 1,
        'quantity': 1,
        'omzet': '51000',
        'modal': '50000',
        'profit': '1000',
      },
      'cash_withdrawal': {
        'transactions': 1,
        'quantity': 1,
        'omzet': '20000',
        'modal': '18000',
        'profit': '2000',
      },
    });

    expect(breakdown.dana.transactions, 2);
    expect(breakdown.dana.modal, 100000);
    expect(breakdown.dana.profit, 4000);
    expect(breakdown.tokenElectricity.transactions, 1);
    expect(breakdown.tokenElectricity.profit, 2000);
    expect(breakdown.transfer.transactions, 1);
    expect(breakdown.transfer.modal, 50000);
    expect(breakdown.cashWithdrawal.transactions, 1);
    expect(breakdown.cashWithdrawal.modal, 18000);
    expect(breakdown.totalModalExcludingServices, 304000);
  });

  test('recap defaults transfer categories when the API omits them', () {
    final breakdown = RecapBreakdown.fromJson({});

    expect(breakdown.transfer.transactions, 0);
    expect(breakdown.transfer.omzet, 0);
    expect(breakdown.cashWithdrawal.transactions, 0);
    expect(breakdown.cashWithdrawal.omzet, 0);
  });
}

Product _product({required String id, required String barcode}) {
  return Product(
    id: id,
    name: 'Telkomsel - Data - 10GB',
    barcode: barcode,
    costPrice: 20000,
    sellingPrice: 25000,
    stock: 1,
    category: 'Voucher',
  );
}

class _VoucherBatchAdapter implements HttpClientAdapter {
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
          'products': [
            _productJson(id: 'voucher-1', barcode: 'CODE-1'),
            _productJson(id: 'voucher-2', barcode: 'CODE-2'),
          ],
        },
      }),
      201,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _VoucherEmployeeRequestAdapter implements HttpClientAdapter {
  String? lastPostPath;
  Map<String, dynamic>? lastPostBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'POST') {
      lastPostPath = options.path;
      final data = options.data;
      if (data is Map<String, dynamic>) {
        lastPostBody = data;
      } else if (data is String) {
        lastPostBody = jsonDecode(data) as Map<String, dynamic>;
      }
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': options.path == '/api/vouchers/batch'
              ? {
                  'request_ids': ['request-batch-1'],
                }
              : {'request_id': 'request-single-1'},
        }),
        202,
        headers: {
          'content-type': ['application/json'],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': options.path == '/api/products' ? {'products': []} : {},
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

class _VoucherUpdateAdapter implements HttpClientAdapter {
  RequestOptions? request;
  Map<String, dynamic>? requestBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    request = options;
    final data = options.data;
    if (data is Map<String, dynamic>) {
      requestBody = data;
    } else if (data is String) {
      requestBody = jsonDecode(data) as Map<String, dynamic>;
    }

    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'product': {
            ..._productJson(id: 'voucher-sold', barcode: 'NEW-CODE'),
            'name': 'Telkomsel - Data - 12GB',
            'cost_price': 21000,
            'selling_price': 26000,
            'stock_quantity': 0,
          },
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

class _SaleCartAdapter implements HttpClientAdapter {
  Map<String, dynamic>? requestBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = options.data;
    if (data is Map<String, dynamic>) {
      requestBody = data;
    } else if (data is String) {
      requestBody = jsonDecode(data) as Map<String, dynamic>;
    }

    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          'sale': {
            'id': 'sale-id',
            'transaction_number': 'TRX-1',
            'total_amount': 260,
            'total_profit': 20,
          },
          'items': [{}, {}],
        },
      }),
      201,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _productJson({
  required String id,
  required String barcode,
}) {
  return {
    'id': id,
    'name': 'Telkomsel - Data - 10GB',
    'category': 'Voucher',
    'barcode': barcode,
    'cost_price': 20000,
    'selling_price': 25000,
    'stock_quantity': 1,
    'track_stock': 1,
  };
}

class _RecordingSaleRepository extends SaleApiRepository {
  String? productName;
  String? notes;

  @override
  Future<SaleSaveResult> createManualSale({
    required String productName,
    required int quantity,
    required int costPrice,
    required int sellingPrice,
    String? notes,
  }) async {
    this.productName = productName;
    this.notes = notes;
    return const SaleSaveResult(
      saleId: 'sale-id',
      transactionNumber: 'TRX-1',
      total: 52000,
      profit: 2000,
      itemCount: 1,
    );
  }
}
