import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/features/history/data/history_repository.dart';
import 'package:qq_jaya_cell/features/receipts/data/combined_receipt_document.dart';
import 'package:qq_jaya_cell/features/receipts/data/thermal_receipt_builder.dart';
import 'package:qq_jaya_cell/features/services/data/service_repository.dart';
import 'package:qq_jaya_cell/features/settings/data/store_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'combined note prints selected sale and service in one receipt',
    () async {
      final saleSummary = SaleSummary.fromJson({
        'id': 'sale-id',
        'transaction_number': 'TRX-001',
        'sold_at': '2026-11-22 09:00:00',
        'total_amount': 50000,
        'total_cost': 40000,
        'total_profit': 10000,
        'payment_method': 'cash',
        'paid_amount': 50000,
        'change_amount': 0,
        'item_count': 1,
        'item_names': 'Casing',
        'item_categories': 'Barang',
      });
      final saleItem = SaleItemSnapshot(
        id: 'sale-item-id',
        saleId: 'sale-id',
        productId: 'product-id',
        productName: 'Casing',
        quantity: 1,
        unitCost: 40000,
        unitPrice: 50000,
        lineCost: 40000,
        lineTotal: 50000,
        lineProfit: 10000,
        productCategory: 'Barang',
      );
      final serviceJob = ServiceJob(
        id: 'service-id',
        serviceNumber: 'SV-001',
        deviceName: 'Samsung A54',
        serviceName: 'Ganti layar',
        customerName: 'Pelanggan',
        customerWhatsapp: '08123456789',
        servicePrice: 100000,
        partsCost: 20000,
        deliveryCost: 0,
        totalPaid: 0,
        remainingPayment: 100000,
        status: ServiceStatus.working,
        paymentStatus: ServicePaymentStatus.unpaid,
        receivedAt: DateTime.utc(2026, 11, 22, 10),
        warrantyValue: null,
        warrantyUnit: null,
        warrantyStartedAt: null,
        warrantyEndsAt: null,
      );
      final entries = [
        CombinedReceiptEntry(
          item: HistoryItem.sale(saleSummary),
          sale: SaleDetail(summary: saleSummary, items: [saleItem]),
        ),
        CombinedReceiptEntry(
          item: HistoryItem.service(serviceJob),
          service: ServiceDetail(service: serviceJob, payments: const []),
        ),
      ];
      final lines = CombinedReceiptDocument.linesFromEntries(entries);

      expect(
        lines
            .where((line) => line.amount != null)
            .fold<int>(0, (sum, line) => sum + line.amount!),
        150000,
      );
      final serviceTransactionIndex = lines.indexWhere(
        (line) => line.text == 'No. Transaksi: SV-001',
      );
      final serviceItemsIndex = lines.indexWhere(
        (line) => line.text == 'Jasa servis - Samsung A54',
      );
      final productItemsIndex = lines.indexWhere(
        (line) => line.text == 'Casing x1',
      );
      expect(lines[serviceTransactionIndex - 1].isSeparator, isTrue);
      expect(lines[serviceTransactionIndex + 1].text, startsWith('Garansi:'));
      expect(lines[serviceItemsIndex - 1].isSeparator, isTrue);
      expect(lines[productItemsIndex - 1].isSeparator, isTrue);

      final pdf = await CombinedReceiptDocument.buildPdf(
        entries: entries,
        settings: StoreSettings.defaults,
      );
      final thermal = latin1.decode(
        await ThermalReceiptBuilder.combinedReceipt(
          entries: entries,
          settings: StoreSettings.defaults,
        ),
        allowInvalid: true,
      );

      expect(utf8.decode(pdf.take(4).toList()), '%PDF');
      expect(thermal, isNot(contains('MENU KASIR')));
      expect(thermal, isNot(contains('2 transaksi')));
      expect(thermal, isNot(contains('Dibayar:')));
      expect(thermal, isNot(contains('PENJUALAN BARANG')));
      expect(thermal, isNot(contains('SUBTOTAL')));
      expect(thermal, isNot(contains('Status:')));
      expect(thermal, isNot(contains('Status Bayar:')));
      expect(thermal, contains('No. Transaksi: SV-001'));
      expect(thermal, isNot(contains('No. Transaksi: TRX-001')));
      expect(thermal, isNot(contains('Tanggal:')));
      expect(thermal, contains('Garansi:'));
      expect(thermal, contains('No. HP: 08123456789'));
      expect(thermal, contains('Casing'));
      expect(thermal, contains('Pelanggan'));
      expect(thermal, contains('Rp 150.000'));
      expect(
        thermal.indexOf('Jasa servis - Samsung A54'),
        lessThan(thermal.indexOf('Casing')),
      );
      expect(
        thermal.indexOf('No. Transaksi: SV-001'),
        lessThan(thermal.indexOf('Garansi:')),
      );
    },
  );
}
