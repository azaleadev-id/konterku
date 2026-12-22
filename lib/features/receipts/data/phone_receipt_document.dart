import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../phones/data/phone_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import 'store_logo_image.dart';

class PhoneReceiptDocument {
  const PhoneReceiptDocument._();

  static const _paperWidth = 58 * PdfPageFormat.mm;
  static const _paperHeight = 320 * PdfPageFormat.mm;
  static const _margin = 4 * PdfPageFormat.mm;

  static Future<Uint8List> buildPdf({
    required PhoneStockItem phone,
    required StoreSettings settings,
  }) async {
    final document = pw.Document();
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
                  'STRUK PENJUALAN HP',
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                _divider(),
                _row(
                  'Kode',
                  phone.phoneCode.isEmpty ? phone.id : phone.phoneCode,
                ),
                if (phone.saleDate != null)
                  _row('Tanggal', formatShortDateTime(phone.saleDate!)),
                if (phone.buyerName.trim().isNotEmpty)
                  _row('Pembeli', phone.buyerName),
                _row('HP', phone.deviceName),
                if (phone.condition.trim().isNotEmpty)
                  _row('Kondisi', phone.condition),
                _row('Garansi', phone.isSold ? 'Sesuai kesepakatan' : '-'),
                _divider(),
                _row(
                  'Harga Jual',
                  formatRupiah(phone.targetOrSellingPrice ?? 0),
                  bold: true,
                ),
                _row('Metode', 'Tunai'),
                _divider(),
                _center(settings.closingMessage.trim(), fontSize: 7),
                pw.SizedBox(height: 4),
                _center(
                  'Barang yang sudah dibeli tidak dapat dikembalikan.',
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
