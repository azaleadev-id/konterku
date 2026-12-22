import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/products/presentation/change_requests_page.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  testWidgets('owner approves pending employee stock request', (tester) async {
    final adapter = _ChangeRequestsAdapter();
    final originalAdapter = ApiClient.instance.httpClientAdapter;
    ApiClient.instance.httpClientAdapter = adapter;
    addTearDown(() => ApiClient.instance.httpClientAdapter = originalAdapter);

    await tester.pumpWidget(const MaterialApp(home: ChangeRequestsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Tambah stok · Kabel USB'), findsOneWidget);
    expect(find.text('Tambah 6 unit'), findsOneWidget);
    expect(find.text('Alasan: Barang datang'), findsOneWidget);
    await tester.tap(find.text('Setujui'));
    await tester.pumpAndSettle();

    expect(adapter.reviewedPath, '/api/change-requests/request-1/review');
    expect(adapter.reviewBody['decision'], 'approved');
    expect(find.text('Tidak ada permintaan yang menunggu.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ChangeRequestsAdapter implements HttpClientAdapter {
  var reviewed = false;
  String? reviewedPath;
  Map<String, dynamic> reviewBody = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path == '/') {
      return _response(200, {'success': true, 'data': {}});
    }
    if (options.path == '/api/change-requests/request-1/review') {
      reviewed = true;
      reviewedPath = options.path;
      reviewBody = Map<String, dynamic>.from(options.data as Map);
      return _response(200, {
        'success': true,
        'data': {'status': 'approved'},
      });
    }
    return _response(200, {
      'success': true,
      'data': {
        'requests': reviewed
            ? []
            : [
                {
                  'id': 'request-1',
                  'entity_type': 'stock',
                  'entity_id': 'product-1',
                  'operation': 'stock_in',
                  'reason': 'Barang datang',
                  'before_data': jsonEncode({
                    'product_name': 'Kabel USB',
                    'quantity_before': 2,
                  }),
                  'requested_data': jsonEncode({'quantity': 6}),
                  'created_at': '2026-12-19 10:00:00',
                },
              ],
      },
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
