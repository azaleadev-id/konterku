import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/features/services/data/service_repository.dart';

void main() {
  test('delivery cost is a business cost, not part of customer invoice', () {
    final service = ServiceJob(
      id: 'service-id',
      serviceNumber: 'SV-001',
      deviceName: 'Samsung A54',
      serviceName: 'Ganti layar',
      customerName: 'Pelanggan',
      servicePrice: 100000,
      partsCost: 20000,
      deliveryCost: 10000,
      totalPaid: 0,
      remainingPayment: 100000,
      status: ServiceStatus.working,
      paymentStatus: ServicePaymentStatus.unpaid,
      receivedAt: DateTime(2026, 11, 22),
      warrantyValue: null,
      warrantyUnit: null,
      warrantyStartedAt: null,
      warrantyEndsAt: null,
    );

    expect(service.invoiceTotal, 100000);
    expect(service.profit, 70000);
  });

  test('stale API totals do not keep delivery in the customer balance', () {
    final service = ServiceJob.fromJson({
      'id': 'service-id',
      'service_number': 'SV-001',
      'device_name': 'Samsung A54',
      'service_name': 'Ganti layar',
      'service_price': 100000,
      'parts_cost': 20000,
      'delivery_cost': 10000,
      'total_paid': 100000,
      'remaining_payment': 10000,
      'service_status': 'completed',
      'payment_status': 'down_payment',
      'received_at': '2026-11-22 00:00:00',
    });

    expect(service.invoiceTotal, 100000);
    expect(service.remainingPayment, 0);
    expect(service.paymentStatus, ServicePaymentStatus.paid);
  });

  test('service products join the invoice while preserving their margin', () {
    final detail = ServiceDetail.fromJson({
      'service': {
        'id': 'service-id',
        'service_number': 'SV-001',
        'device_name': 'Samsung A54',
        'service_name': 'Ganti layar',
        'service_price': 100000,
        'parts_cost': 20000,
        'delivery_cost': 10000,
        'items_total': 25000,
        'items_profit': 5000,
        'total_paid': 100000,
        'service_status': 'working',
        'received_at': '2026-11-22 00:00:00',
      },
      'items': [
        {
          'id': 'item-id',
          'product_id': 'product-id',
          'product_name': 'Casing',
          'quantity': 1,
          'unit_cost': 20000,
          'unit_price': 25000,
          'line_cost': 20000,
          'line_total': 25000,
          'line_profit': 5000,
        },
      ],
      'payments': [],
    });

    expect(detail.service.invoiceTotal, 125000);
    expect(detail.service.remainingPayment, 25000);
    expect(detail.service.paymentStatus, ServicePaymentStatus.downPayment);
    expect(detail.service.profit, 75000);
    expect(detail.items.single.productName, 'Casing');
  });
}
