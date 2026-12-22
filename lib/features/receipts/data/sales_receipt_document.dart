import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../history/data/history_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import 'store_logo_image.dart';

class SalesReceiptDocument {
  const SalesReceiptDocument._();

  static const _paperWidth = 58 * PdfPageFormat.mm;
  static const _paperHeight = 420 * PdfPageFormat.mm;
  static const _margin = 4 * PdfPageFormat.mm;

  static Future<Uint8List> buildPdf({
    required SaleDetail detail,
    required StoreSettings settings,
  }) async {
    final document = pw.Document();
    final summary = detail.summary;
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
                _row(
                  'No',
                  summary.transactionNumber.isEmpty
                      ? summary.id
                      : summary.transactionNumber,
                ),
                _row('Waktu', formatShortDateTime(summary.soldAt)),
                _row('Bayar', _paymentLabel(summary.paymentMethod)),
                _divider(),
                ...detail.items.map(_itemBlock),
                _divider(),
                _row('Total', formatRupiah(summary.total), bold: true),
                if (summary.paymentMethod == 'cash' ||
                    summary.paidAmount > summary.total) ...[
                  _row('Tunai', formatRupiah(summary.paidAmount)),
                  _row('Kembali', formatRupiah(summary.changeAmount)),
                ],
                _divider(),
                _center(settings.closingMessage.trim(), fontSize: 7),
                pw.SizedBox(height: 4),
                _center(
                  'Barang yang sudah dibeli tidak dapat dikembalikan atau ditukar.',
                  fontSize: 6.5,
                ),
                _center(
                  'Periksa barang sebelum meninggalkan toko.',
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

  static pw.Widget _itemBlock(SaleItemSnapshot item) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            item.productName,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          _row(
            '${item.quantity} x ${formatRupiah(item.unitPrice)}',
            formatRupiah(item.lineTotal),
          ),
        ],
      ),
    );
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

  static String _paymentLabel(String value) {
    return switch (value) {
      'transfer' => 'Transfer',
      'qris' => 'QRIS',
      'cash' => 'Tunai',
      _ => value.trim().isEmpty ? '-' : value,
    };
  }
}
