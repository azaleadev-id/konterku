import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/recaps/presentation/recaps_page.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  testWidgets('recap shows transfer categories without exposing modal values', (
    tester,
  ) async {
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = _RecapAdapter();
    addTearDown(() {
      ApiClient.instance.httpClientAdapter = originalAdapter;
    });

    await tester.pumpWidget(const MaterialApp(home: RecapsPage()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Transfer'),
      250,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Tarik Tunai'), findsOneWidget);
    expect(find.text('Penjualan per Karyawan'), findsOneWidget);
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('Budi'), findsOneWidget);
    expect(find.textContaining('419.000'), findsWidgets);
    expect(find.textContaining('0 transaksi'), findsWidgets);
    expect(find.textContaining('51.000'), findsOneWidget);
    expect(find.textContaining('20.000'), findsOneWidget);
    expect(find.text('Modal Stok Tersimpan'), findsNothing);
    expect(find.textContaining('Modal Rp 100.000'), findsNothing);
    expect(find.textContaining('Total Modal'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _RecapAdapter implements HttpClientAdapter {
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
          'period': {'from': '2026-11-22', 'to': '2026-11-22'},
          'summary': {
            'omzet': '125000',
            'gross_profit': '25000',
            'expenses': '0',
            'net_profit': '25000',
            'transactions': 1,
          },
          'breakdown': {
            'products': {
              'transactions': 1,
              'quantity': 1,
              'omzet': '125000',
              'modal': '100000',
              'profit': '25000',
            },
            'services': {},
            'phones': {},
            'vouchers': {},
            'pulsa': {},
            'data_packages': {},
            'dana': {},
            'token_electricity': {},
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
            'expenses': {},
          },
          'products': [],
          'expenses_by_category': [],
          'sales_by_employee': [
            {
              'employee_id': 'employee-1',
              'employee_name': 'Ani',
              'transactions': 1,
              'sales_total': '419000',
            },
            {
              'employee_id': 'employee-2',
              'employee_name': 'Budi',
              'transactions': 0,
              'sales_total': '0',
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
