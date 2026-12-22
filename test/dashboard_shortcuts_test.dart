import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/dashboard/presentation/dashboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/authenticated_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useAuthenticatedApiClientForTests();

  testWidgets('top-up dashboard shortcut opens its module', (tester) async {
    final previousAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _DashboardAdapter();
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = previousAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pulsa & Top Up'));
    await tester.tap(find.text('Pulsa & Top Up'));
    await tester.pumpAndSettle();

    expect(find.text('Beli Token Listrik'), findsOneWidget);
    expect(find.text('Isi Saldo DANA'), findsOneWidget);
  });

  testWidgets('Menu Kasir dashboard shortcut opens selectable history', (
    tester,
  ) async {
    final previousAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _DashboardAdapter();
    SharedPreferences.setMockInitialValues({});
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = previousAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Menu Kasir'));
    await tester.tap(find.text('Menu Kasir'));
    await tester.pumpAndSettle();

    expect(find.text('Menu Kasir'), findsOneWidget);
    expect(
      find.text('Belum ada transaksi penjualan atau servis'),
      findsOneWidget,
    );
  });
}

class _DashboardAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    final data = switch (path) {
      '/' => {'name': 'QQ Jaya Cell API', 'version': '1.7.0'},
      _ => {
        'services': <Object>[],
        'sales': <Object>[],
        'phones': <Object>[],
        'expenses': <Object>[],
        'low_stock': <Object>[],
        'recent_transactions': <Object>[],
        'sales_chart': <Object>[],
      },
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
