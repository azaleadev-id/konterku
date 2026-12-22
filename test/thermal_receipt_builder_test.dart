import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/utils/formatters.dart';
import 'package:qq_jaya_cell/features/receipts/data/thermal_receipt_builder.dart';
import 'package:qq_jaya_cell/features/services/data/service_repository.dart';
import 'package:qq_jaya_cell/features/settings/data/store_settings_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'service receipt omits delivery cost and keeps warranty and footer',
    () async {
      final service = ServiceJob(
        id: 'service-1',
        serviceNumber: 'SRV-001',
        deviceName: 'Test Phone',
        serviceName: 'Ganti layar',
        customerName: 'Pelanggan',
        customerWhatsapp: '08123456789',
        servicePrice: 150000,
        partsCost: 15000,
        itemsTotal: 60000,
        itemsProfit: 20000,
        deliveryCost: 25000,
        totalPaid: 50000,
        remainingPayment: 160000,
        status: ServiceStatus.working,
        paymentStatus: ServicePaymentStatus.downPayment,
        receivedAt: DateTime.utc(2026, 11, 21),
        warrantyValue: 3,
        warrantyUnit: 'day',
        warrantyStartedAt: null,
        warrantyEndsAt: null,
      );
      const settings = StoreSettings(
        storeName: 'Toko',
        address: '',
        whatsapp: '',
        logoPath: '',
        closingMessage: 'Footer kustom',
        showLogo: false,
        copyCount: 1,
        printerName: '',
        printerAddress: '',
      );

      final bytes = await ThermalReceiptBuilder.serviceReceipt(
        detail: ServiceDetail(
          service: service,
          payments: [
            ServicePayment(
              id: 'payment-1',
              type: 'down_payment',
              method: 'cash',
              amount: 50000,
              paidAt: DateTime.utc(2026, 11, 21),
            ),
          ],
          items: const [
            ServiceLineItem(
              id: 'item-1',
              productId: 'product-1',
              productName: 'Casing',
              quantity: 2,
              unitCost: 20000,
              unitPrice: 30000,
              lineCost: 40000,
              lineTotal: 60000,
              lineProfit: 20000,
            ),
          ],
        ),
        settings: settings,
      );
      final output = latin1.decode(bytes, allowInvalid: true);

      expect(service.profit, 130000);
      expect(output, contains('BARANG TAMBAHAN'));
      expect(output, contains('Casing'));
      expect(output, contains(formatRupiah(60000)));
      final divider = '-' * 32;
      final receiptNumberIndex = output.indexOf('No: SRV-001');
      final customerNameIndex = output.indexOf('Pelanggan: Pelanggan');
      final customerPhoneIndex = output.indexOf('No. HP: 08123456789');
      final dateIndex = output.indexOf(formatShortDateTime(service.receivedAt));
      final dividerBeforeCustomer = output.indexOf(divider, receiptNumberIndex);
      final dividerAfterCustomer = output.indexOf(divider, customerPhoneIndex);
      expect(dividerBeforeCustomer, greaterThan(receiptNumberIndex));
      expect(dividerBeforeCustomer, lessThan(customerNameIndex));
      expect(dividerAfterCustomer, greaterThan(customerPhoneIndex));
      expect(dividerAfterCustomer, lessThan(dateIndex));
      expect(
        output.indexOf('No: SRV-001'),
        lessThan(output.indexOf('Pelanggan: Pelanggan')),
      );
      expect(
        output.indexOf('Pelanggan: Pelanggan'),
        lessThan(output.indexOf('No. HP: 08123456789')),
      );
      expect(
        output.indexOf('No. HP: 08123456789'),
        lessThan(output.indexOf(formatShortDateTime(service.receivedAt))),
      );
      expect(output, contains('Status Pekerjaan: Dikerjakan'));
      expect(output, contains('Status Pembayaran: DP'));
      expect(output.indexOf('Harga Servis'), lessThan(output.indexOf('DP')));
      expect(output, contains('Sisa Pembayaran'));
      expect(output.indexOf('DP'), lessThan(output.indexOf('Sisa Pembayaran')));
      expect(
        output.indexOf('Sisa Pembayaran'),
        lessThan(output.indexOf('TOTAL')),
      );
      expect(output, contains(formatRupiah(service.remainingPayment)));
      expect(
        output.indexOf('TOTAL'),
        lessThan(output.indexOf('Status Pembayaran:')),
      );
      expect(output, isNot(contains('Ongkir')));
      expect(output, isNot(contains(formatRupiah(service.deliveryCost))));
      expect(output, contains(formatRupiah(service.totalPaid)));
      expect(
        output,
        matches(
          RegExp(
            'TOTAL.*?${RegExp.escape(formatRupiah(service.invoiceTotal))}',
            dotAll: true,
          ),
        ),
      );
      expect(
        output,
        isNot(
          contains(formatRupiah(service.servicePrice + service.deliveryCost)),
        ),
      );
      expect(output, isNot(contains('Riwayat Pembayaran')));
      expect(output, contains('Garansi: 3 hari'));
      expect(output, contains('Footer kustom'));
    },
  );

  test('service receipt omits DP when payment is settled', () async {
    final service = ServiceJob(
      id: 'service-2',
      serviceNumber: 'SRV-002',
      deviceName: 'Test Phone',
      serviceName: 'Ganti layar',
      customerName: 'Pelanggan',
      customerWhatsapp: '08123456789',
      servicePrice: 150000,
      partsCost: 15000,
      deliveryCost: 25000,
      totalPaid: 150000,
      remainingPayment: 0,
      status: ServiceStatus.completed,
      paymentStatus: ServicePaymentStatus.paid,
      receivedAt: DateTime.utc(2026, 11, 21),
      warrantyValue: null,
      warrantyUnit: null,
      warrantyStartedAt: null,
      warrantyEndsAt: null,
    );
    const settings = StoreSettings(
      storeName: 'Toko',
      address: '',
      whatsapp: '',
      logoPath: '',
      closingMessage: '',
      showLogo: false,
      copyCount: 1,
      printerName: '',
      printerAddress: '',
    );

    final bytes = await ThermalReceiptBuilder.serviceReceipt(
      detail: ServiceDetail(service: service, payments: const []),
      settings: settings,
    );
    final output = latin1.decode(bytes, allowInvalid: true);

    expect(output, contains('Status Pekerjaan: Selesai'));
    expect(output, contains('Status Pembayaran: Lunas'));
    expect(output, isNot(contains('DP')));
    expect(output, isNot(contains('Sisa Pembayaran')));
  });
}
