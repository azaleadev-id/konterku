import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/network/api_client.dart';

/// Supplies the bearer identity required by authenticated repository calls.
/// HTTP adapters in these tests replace the server; this token is never sent
/// outside the in-process fake adapter.
void useAuthenticatedApiClientForTests() {
  setUp(() {
    ApiClient.setBearerToken(
      'test-bearer-token',
      role: 'owner',
      userId: 'test-owner',
      ownerId: 'test-owner',
    );
  });

  tearDown(() {
    ApiClient.setBearerToken(null);
  });
}
