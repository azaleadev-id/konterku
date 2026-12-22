import 'dart:convert';

import '../../../core/network/api_client.dart';

class ChangeRequestRepository {
  const ChangeRequestRepository();

  Future<List<ProductChangeRequest>> fetchPending() async {
    final response = await ApiClient.getJson(
      '/api/change-requests?status=pending',
    );
    final data = response['data'];
    if (data is! Map<String, dynamic> || data['requests'] is! List) {
      throw const ApiException('Respons permintaan perubahan tidak valid.');
    }
    return (data['requests'] as List)
        .whereType<Map<String, dynamic>>()
        .map(ProductChangeRequest.fromJson)
        .toList();
  }

  Future<void> review(String id, {required bool approve, String? note}) async {
    await ApiClient.postJson(
      '/api/change-requests/$id/review',
      data: {
        'decision': approve ? 'approved' : 'rejected',
        if (note != null && note.trim().isNotEmpty) 'review_note': note.trim(),
      },
    );
  }
}

class ProductChangeRequest {
  const ProductChangeRequest({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.reason,
    required this.before,
    required this.requested,
    required this.createdAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String operation;
  final String reason;
  final Map<String, dynamic> before;
  final Map<String, dynamic> requested;
  final String createdAt;

  String get title {
    if (entityType == 'product' && operation == 'create') {
      return 'Barang baru · ${requested['name'] ?? 'Barang'}';
    }
    if (entityType == 'sale' && operation == 'delete') {
      return 'Pembatalan penjualan';
    }
    if (entityType == 'stock' && operation == 'stock_in') {
      return 'Tambah stok · ${before['product_name'] ?? 'Barang'}';
    }
    if (entityType == 'product' && operation == 'delete') {
      return 'Hapus barang · ${before['name'] ?? 'Barang'}';
    }
    if (operation == 'update') {
      return 'Perubahan $entityType';
    }
    if (operation == 'delete') {
      return 'Hapus $entityType';
    }
    return 'Perubahan barang';
  }

  String get summary {
    if (entityType == 'product' && operation == 'create') {
      return 'Stok awal ${requested['stock_quantity'] ?? 0} unit · Harga jual ${requested['selling_price'] ?? 0}';
    }
    if (entityType == 'sale' && operation == 'delete') {
      return 'Transaksi ${before['transaction_number'] ?? entityId} akan dibatalkan dan stok dikembalikan.';
    }
    if (entityType == 'stock' && operation == 'stock_in') {
      return 'Tambah ${requested['quantity'] ?? 0} unit';
    }
    if (entityType == 'product' && operation == 'delete') {
      return 'Barang akan dihapus setelah disetujui.';
    }
    return 'Operasi: $operation';
  }

  factory ProductChangeRequest.fromJson(Map<String, dynamic> json) {
    return ProductChangeRequest(
      id: json['id']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? '',
      entityId: json['entity_id']?.toString() ?? '',
      operation: json['operation']?.toString() ?? '',
      reason: json['reason']?.toString() ?? '',
      before: _decodeObject(json['before_data']),
      requested: _decodeObject(json['requested_data']),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

Map<String, dynamic> _decodeObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is String) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return const {};
    }
  }
  return const {};
}
