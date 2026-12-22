import '../network/api_client.dart';
import 'offline_operation_store.dart';

class OfflineSyncService {
  OfflineSyncService._();

  static final OfflineSyncService instance = OfflineSyncService._();
  final _store = OfflineOperationStore.instance;
  bool _isFlushing = false;

  Future<int> pendingCount(String userId) => _store.count(userId);

  Future<int> flush(String userId) async {
    if (_isFlushing) return await _store.count(userId);
    _isFlushing = true;
    try {
      for (final operation in await _store.pending(userId)) {
        try {
          await ApiClient.postJson(operation.path, data: operation.payload);
          await _store.remove(operation.id);
        } on ApiException {
          // Keep this operation and later operations in order for manual retry.
          break;
        }
      }
      return await _store.count(userId);
    } finally {
      _isFlushing = false;
    }
  }
}
