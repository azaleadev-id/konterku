import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../settings/data/store_settings_repository.dart';
import '../../services/data/service_repository.dart';
import 'store_logo_image.dart';

class ServiceReceiptDocument {
  const ServiceReceiptDocument._();

  static const _paperWidth = 58 * PdfPageFormat.mm;
  static const _paperHeight = 420 * PdfPageFormat.mm;
  static const _margin = 4 * PdfPageFormat.mm;

  static Future<Uint8List> buildPdf({
    required ServiceDetail detail,
    required StoreSettings settings,
  }) async {
    final document = pw.Document();
    final service = detail.service;
    final receiptItems = detail.customerReceiptItems;
    final logo = await loadStoreLogo(settings);

    document.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(
          _paperWidth,
          _paperHeight,
          marginAll: _margin,
        ),
        build: (context) {
          return pw.DefaultTextStyle(
            style: const pw.TextStyle(fontSize: 8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                storeLogoWidget(logo),
                _center(
                  settings.storeName,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
                if (settings.address.trim().isNotEmpty)
                  _center(settings.address.trim(), fontSize: 7),
                if (settings.whatsapp.trim().isNotEmpty)
                  _center('WA: ${settings.whatsapp.trim()}', fontSize: 7),
                _divider(),
                _center(
                  'STRUK SERVIS',
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                _divider(),
                _row(
                  'No',
                  service.serviceNumber.isEmpty
                      ? service.id
                      : service.serviceNumber,
                ),
                if (service.customerName.trim().isNotEmpty ||
                    service.customerWhatsapp.trim().isNotEmpty) ...[
                  _divider(),
                  if (service.customerName.trim().isNotEmpty)
                    _row('Pelanggan', service.customerName.trim()),
                  if (service.customerWhatsapp.trim().isNotEmpty)
                    _row('No. HP', service.customerWhatsapp.trim()),
                  _divider(),
                ],
                _row('Tanggal', formatShortDateTime(service.receivedAt)),
                _row('HP', service.deviceName),
                _row('Pekerjaan', service.serviceName),
                _row('Status Pekerjaan', service.status.label),
                _row('Garansi', service.warrantyLabel),
                _divider(),
                _row('Biaya Servis', formatRupiah(service.servicePrice)),
                if (receiptItems.isNotEmpty) ...[
                  _divider(),
                  _row('Barang Tambahan', ''),
                  for (final item in receiptItems)
                    _row(
                      '${item.productName} x${item.quantity}',
                      formatRupiah(item.lineTotal),
                    ),
                  _divider(),
                ],
                if (service.paymentStatus == ServicePaymentStatus.downPayment)
                  _row('DP', formatRupiah(service.totalPaid)),
                if (service.paymentStatus != ServicePaymentStatus.paid)
                  _row(
                    'Sisa Pembayaran',
                    formatRupiah(service.remainingPayment),
                  ),
                _row(
                  'Total Tagihan',
                  formatRupiah(service.invoiceTotal),
                  bold: true,
                ),
                _row('Status Pembayaran', service.paymentStatus.label),
                _divider(),
                _center(settings.closingMessage.trim(), fontSize: 7),
                pw.SizedBox(height: 4),
                _center(
                  'Simpan struk ini sebagai bukti servis.',
                  fontSize: 6.5,
                ),
              ],
            ),
          );
        },
      ),
    );

    return document.save();
  }

  static pw.Widget _row(String label, String value, {bool bold = false}) {
    final style = bold ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null;
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: pw.Text(label, style: style)),
          pw.SizedBox(width: 4),
          pw.Expanded(
            child: pw.Text(value, textAlign: pw.TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }

  static pw.Widget _center(
    String text, {
    double fontSize = 8,
    pw.FontWeight? fontWeight,
  }) {
    return pw.Text(
      text,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(fontSize: fontSize, fontWeight: fontWeight),
    );
  }

  static pw.Widget _divider() {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Text('-' * 32, textAlign: pw.TextAlign.center),
    );
  }
}
