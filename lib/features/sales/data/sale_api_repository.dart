import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/offline/offline_operation_store.dart';
import '../../../core/utils/formatters.dart';
import '../../products/data/product.dart';

class SaleApiRepository {
  const SaleApiRepository();

  static const _uuid = Uuid();

  Future<void> deleteSale(String id, {String? reason}) async {
    await ApiClient.deleteJson(
      '/api/sales/$id',
      data: !ApiClient.isOwner && reason != null ? {'reason': reason} : null,
    );
  }

  Future<SaleSaveResult> createProductSale({
    required Product product,
    required int quantity,
    required int sellingPrice,
  }) {
    final total = sellingPrice * quantity;
    return _createSale(
      items: [
        {
          'product_id': product.id,
          'quantity': quantity,
          'unit_price': sellingPrice,
        },
      ],
      paidAmount: total,
    );
  }

  Future<SaleSaveResult> createManualSale({
    required String productName,
    required int quantity,
    required int costPrice,
    required int sellingPrice,
    String? notes,
  }) {
    final total = sellingPrice * quantity;
    return _createSale(
      items: [
        SaleItemDraft.manual(
          productName: productName,
          quantity: quantity,
          unitCost: costPrice,
          unitPrice: sellingPrice,
        ).toApiPayload(),
      ],
      paidAmount: total,
      notes: notes,
    );
  }

  Future<SaleSaveResult> createCartSale({
    required List<SaleItemDraft> items,
    String paymentMethod = 'cash',
    int? paidAmount,
  }) {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'Keranjang penjualan kosong.');
    }

    return _createSale(
      items: items.map((item) => item.toApiPayload()).toList(),
      paidAmount:
          paidAmount ?? items.fold(0, (total, item) => total + item.lineTotal),
      paymentMethod: paymentMethod,
    );
  }

  Future<SaleSaveResult> _createSale({
    required List<Map<String, Object?>> items,
    required int paidAmount,
    String paymentMethod = 'cash',
    String? notes,
  }) async {
    final cleanNotes = notes?.trim();
    final id = _uuid.v4();
    final payload = <String, dynamic>{
      'id': id,
      'payment_method': paymentMethod,
      'paid_amount': paidAmount,
      'items': items,
      if (cleanNotes != null && cleanNotes.isNotEmpty) 'notes': cleanNotes,
    };
    late final Map<String, dynamic> response;
    try {
      response = await ApiClient.postJson('/api/sales', data: payload);
    } on ApiNetworkException {
      final userId = ApiClient.currentUserId;
      if (userId == null) rethrow;
      await OfflineOperationStore.instance.enqueue(
        id: id,
        ownerUserId: userId,
        method: 'POST',
        path: '/api/sales',
        payload: payload,
      );
      return SaleSaveResult(
        saleId: id,
        transactionNumber: '',
        total: items.fold(
          0,
          (sum, item) =>
              sum + (item['unit_price'] as int) * (item['quantity'] as int),
        ),
        profit: 0,
        itemCount: items.length,
        isPending: true,
      );
    }

    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Response penjualan tidak valid.');
    }

    final sale = data['sale'];
    if (sale is! Map<String, dynamic>) {
      throw const ApiException('Data penjualan tidak valid.');
    }

    final savedItems = data['items'];
    return SaleSaveResult(
      saleId: sale['id']?.toString() ?? '',
      transactionNumber: sale['transaction_number']?.toString() ?? '',
      total: parseMoney(sale['total_amount']),
      profit: parseMoney(sale['total_profit']),
      itemCount: savedItems is List ? savedItems.length : 0,
    );
  }
}

class SaleItemDraft {
  const SaleItemDraft.product({
    required String productId,
    required int quantity,
    required int unitPrice,
  }) : this(productId: productId, quantity: quantity, unitPrice: unitPrice);

  const SaleItemDraft.manual({
    required String productName,
    required int quantity,
    required int unitCost,
    required int unitPrice,
  }) : this(
         productName: productName,
         quantity: quantity,
         unitCost: unitCost,
         unitPrice: unitPrice,
       );

  const SaleItemDraft({
    this.productId,
    this.productName,
    this.unitCost,
    required this.quantity,
    required this.unitPrice,
  });

  final String? productId;
  final String? productName;
  final int? unitCost;
  final int quantity;
  final int unitPrice;

  int get lineTotal => quantity * unitPrice;

  Map<String, Object?> toApiPayload() {
    return {
      'product_id': productId,
      if (productName != null) 'product_name': productName,
      if (unitCost != null) 'unit_cost': unitCost,
      'quantity': quantity,
      'unit_price': unitPrice,
    };
  }
}

class SaleSaveResult {
  const SaleSaveResult({
    required this.saleId,
    required this.transactionNumber,
    required this.total,
    required this.profit,
    required this.itemCount,
    this.isPending = false,
  });

  final String saleId;
  final String transactionNumber;
  final int total;
  final int profit;
  final int itemCount;
  final bool isPending;
}
