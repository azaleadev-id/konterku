import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';
import 'package:qq_jaya_cell/features/history/data/history_repository.dart';
import 'package:qq_jaya_cell/features/phones/data/phone_repository.dart';

import 'support/authenticated_api_client.dart';

void main() {
  useAuthenticatedApiClientForTests();

  late _RecordingAdapter adapter;
  late HttpClientAdapter originalAdapter;

  setUp(() {
    originalAdapter = ApiClient.instance.httpClientAdapter;
    adapter = _RecordingAdapter();
    ApiClient.instance.httpClientAdapter = adapter;
  });

  tearDown(() {
    ApiClient.instance.httpClientAdapter = originalAdapter;
  });

  test('phone sale history cancels sale and returns item to stock', () async {
    final item = HistoryItem.phoneSale(_soldPhone);

    await const HistoryRepository().deleteHistoryItem(item);

    expect(item.isPhoneSale, isTrue);
    expect(
      adapter.requests.any(
        (request) =>
            request.method == 'DELETE' &&
            request.path == '/api/phones/${_soldPhone.id}/sale',
      ),
      isTrue,
    );
  });

  test('phone purchase history deletes phone record', () async {
    final item = HistoryItem.phonePurchase(_soldPhone);

    await const HistoryRepository().deleteHistoryItem(item);

    expect(item.isPhoneSale, isFalse);
    expect(
      adapter.requests.any(
        (request) =>
            request.method == 'DELETE' &&
            request.path == '/api/phones/${_soldPhone.id}',
      ),
      isTrue,
    );
  });
}

final _soldPhone = PhoneStockItem(
  id: 'phone-id',
  phoneCode: 'HP001',
  deviceName: 'Samsung A54',
  status: PhoneStatus.sold,
  purchasePrice: 3000000,
  targetOrSellingPrice: 3500000,
  profit: 500000,
  condition: 'Bekas',
  sellerName: 'Toko',
  buyerName: 'Pembeli',
  notes: '',
  purchaseDate: DateTime(2026, 1, 1),
  saleDate: DateTime(2026, 1, 2),
);

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
