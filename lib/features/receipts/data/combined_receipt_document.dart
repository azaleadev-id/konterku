import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/formatters.dart';
import '../../history/data/history_repository.dart';
import '../../services/data/service_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import 'store_logo_image.dart';

class CombinedReceiptEntry {
  const CombinedReceiptEntry({required this.item, this.sale, this.service})
    : assert((sale == null) != (service == null));

  final HistoryItem item;
  final SaleDetail? sale;
  final ServiceDetail? service;

  int get total => sale?.summary.total ?? service!.service.invoiceTotal;
}

class CombinedReceiptLine {
  const CombinedReceiptLine.separator()
    : text = '',
      amount = null,
      isSeparator = true;

  const CombinedReceiptLine.detail(this.text)
    : amount = null,
      isSeparator = false;

  const CombinedReceiptLine.item(this.text, this.amount) : isSeparator = false;

  final String text;
  final int? amount;
  final bool isSeparator;
}

class CombinedReceiptDocument {
  const CombinedReceiptDocument._();

  static const _paperWidth = 58 * PdfPageFormat.mm;
  static const _pageHeight = 260 * PdfPageFormat.mm;
  static const _margin = 4 * PdfPageFormat.mm;

  static List<CombinedReceiptLine> linesFromEntries(
    List<CombinedReceiptEntry> entries,
  ) {
    final lines = <CombinedReceiptLine>[];
    final serviceEntries = entries
        .where((entry) => entry.service != null)
        .toList();
    for (final entry in serviceEntries) {
      final service = entry.service!;
      final job = service.service;
      lines
        ..add(const CombinedReceiptLine.separator())
        ..add(CombinedReceiptLine.detail('No. Transaksi: ${job.serviceNumber}'))
        ..add(CombinedReceiptLine.detail('Garansi: ${job.warrantyLabel}'));
      if (job.customerName.trim().isNotEmpty) {
        lines.add(
          CombinedReceiptLine.detail('Pelanggan: ${job.customerName.trim()}'),
        );
      }
      if (job.customerWhatsapp.trim().isNotEmpty) {
        lines.add(
          CombinedReceiptLine.detail('No. HP: ${job.customerWhatsapp.trim()}'),
        );
      }
      lines
        ..add(CombinedReceiptLine.detail('Perangkat: ${job.deviceName}'))
        ..add(CombinedReceiptLine.detail('Pekerjaan: ${job.serviceName}'))
        ..add(const CombinedReceiptLine.separator())
        ..add(
          CombinedReceiptLine.item(
            'Jasa servis - ${job.deviceName}',
            job.servicePrice,
          ),
        );
      for (final item in service.items) {
        lines.add(
          CombinedReceiptLine.item(
            '${item.productName} x${item.quantity}',
            item.lineTotal,
          ),
        );
      }
      if (job.paymentStatus == ServicePaymentStatus.downPayment) {
        lines.add(
          CombinedReceiptLine.detail('DP: ${formatRupiah(job.totalPaid)}'),
        );
      }
      if (job.paymentStatus != ServicePaymentStatus.paid) {
        lines.add(
          CombinedReceiptLine.detail(
            'Sisa Pembayaran: ${formatRupiah(job.remainingPayment)}',
          ),
        );
      }
    }
    final saleEntries = entries.where((entry) => entry.sale != null);
    if (saleEntries.isNotEmpty) {
      lines.add(const CombinedReceiptLine.separator());
      for (final entry in saleEntries) {
        for (final item in entry.sale!.items) {
          lines.add(
            CombinedReceiptLine.item(
              '${item.productName} x${item.quantity}',
              item.lineTotal,
            ),
          );
        }
      }
    }
    return lines;
  }

  static Future<Uint8List> buildPdf({
    required List<CombinedReceiptEntry> entries,
    required StoreSettings settings,
  }) async {
    final document = pw.Document();
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.total);
    final logo = await loadStoreLogo(settings);
    final content = <pw.Widget>[
      storeLogoWidget(logo),
      _center(settings.storeName, fontSize: 12, fontWeight: pw.FontWeight.bold),
      if (settings.address.trim().isNotEmpty)
        _center(settings.address.trim(), fontSize: 7),
      if (settings.whatsapp.trim().isNotEmpty)
        _center('WA: ${settings.whatsapp.trim()}', fontSize: 7),
    ];

    for (final line in linesFromEntries(entries)) {
      if (line.isSeparator) {
        content.add(_divider());
      } else if (line.amount == null) {
        content.add(_detail(line.text));
      } else {
        content.add(_row(line.text, formatRupiah(line.amount!)));
      }
    }

    content
      ..add(_row('TOTAL', formatRupiah(total), bold: true))
      ..add(_divider());
    if (settings.closingMessage.trim().isNotEmpty) {
      content.add(_center(settings.closingMessage.trim(), fontSize: 7));
    }

    document.addPage(
      pw.MultiPage(
        pageFormat: const PdfPageFormat(
          _paperWidth,
          _pageHeight,
          marginAll: _margin,
        ),
        build: (_) => content,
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

  static pw.Widget _detail(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 7)),
    );
  }
}
