import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;

import '../../../core/utils/formatters.dart';
import '../../history/data/history_repository.dart';
import '../../phones/data/phone_repository.dart';
import '../../services/data/service_repository.dart';
import '../../settings/data/store_settings_repository.dart';
import 'combined_receipt_document.dart';

class ThermalReceiptBuilder {
  const ThermalReceiptBuilder._();

  static Future<List<int>> salesReceipt({
    required SaleDetail detail,
    required StoreSettings settings,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    var bytes = <int>[];

    bytes += generator.reset();
    bytes += _header(generator, settings);
    bytes += generator.text(
      'STRUK PENJUALAN',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.text(
      'No: ${detail.summary.transactionNumber}',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      formatShortDateTime(detail.summary.soldAt),
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += _divider(generator);

    for (final item in detail.items) {
      bytes += generator.text(item.productName);
      bytes += generator.row([
        PosColumn(
          text: '${item.quantity} x ${formatRupiah(item.unitPrice)}',
          width: 8,
        ),
        PosColumn(
          text: formatRupiah(item.lineTotal),
          width: 4,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }
    bytes += _divider(generator);
    bytes += generator.row([
      PosColumn(text: 'TOTAL', width: 8, styles: const PosStyles(bold: true)),
      PosColumn(
        text: formatRupiah(detail.summary.total),
        width: 4,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);
    if (detail.summary.paymentMethod.trim().isNotEmpty) {
      bytes += generator.text('Metode: ${detail.summary.paymentMethod}');
    }
    if (detail.summary.paidAmount > 0) {
      bytes += generator.text(
        'Dibayar: ${formatRupiah(detail.summary.paidAmount)}',
      );
    }
    if (detail.summary.changeAmount > 0) {
      bytes += generator.text(
        'Kembali: ${formatRupiah(detail.summary.changeAmount)}',
      );
    }
    if (detail.summary.notes.trim().isNotEmpty) {
      bytes += generator.text('Catatan: ${detail.summary.notes.trim()}');
    }
    bytes += _footer(generator, settings);
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }

  static Future<List<int>> serviceReceipt({
    required ServiceDetail detail,
    required StoreSettings settings,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    var bytes = <int>[];
    final service = detail.service;
    final receiptItems = detail.customerReceiptItems;

    bytes += generator.reset();
    bytes += _header(generator, settings);
    bytes += generator.text(
      'STRUK SERVIS',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.text(
      'No: ${service.serviceNumber}',
      styles: const PosStyles(align: PosAlign.center),
    );
    if (service.customerName.trim().isNotEmpty ||
        service.customerWhatsapp.trim().isNotEmpty) {
      bytes += _divider(generator);
    }
    if (service.customerName.trim().isNotEmpty) {
      bytes += generator.text('Pelanggan: ${service.customerName.trim()}');
    }
    if (service.customerWhatsapp.trim().isNotEmpty) {
      bytes += generator.text('No. HP: ${service.customerWhatsapp.trim()}');
    }
    if (service.customerName.trim().isNotEmpty ||
        service.customerWhatsapp.trim().isNotEmpty) {
      bytes += _divider(generator);
    }
    bytes += generator.text(
      formatShortDateTime(service.receivedAt),
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += _divider(generator);

    bytes += generator.text('HP/Device: ${service.deviceName}');
    bytes += generator.text('Pekerjaan: ${service.serviceName}');
    bytes += generator.text('Status Pekerjaan: ${service.status.label}');
    bytes += generator.text('Garansi: ${service.warrantyLabel}');
    bytes += _divider(generator);

    bytes += generator.row([
      PosColumn(text: 'Harga Servis', width: 8),
      PosColumn(
        text: formatRupiah(service.servicePrice),
        width: 4,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);
    if (receiptItems.isNotEmpty) {
      bytes += _divider(generator);
      bytes += generator.text(
        'BARANG TAMBAHAN',
        styles: const PosStyles(bold: true),
      );
      for (final item in receiptItems) {
        bytes += generator.text(item.productName);
        bytes += generator.row([
          PosColumn(
            text: '${item.quantity} x ${formatRupiah(item.unitPrice)}',
            width: 8,
          ),
          PosColumn(
            text: formatRupiah(item.lineTotal),
            width: 4,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }
      bytes += _divider(generator);
    }
    if (service.paymentStatus == ServicePaymentStatus.downPayment) {
      bytes += generator.row([
        PosColumn(text: 'DP', width: 8),
        PosColumn(
          text: formatRupiah(service.totalPaid),
          width: 4,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }
    if (service.paymentStatus != ServicePaymentStatus.paid) {
      bytes += generator.row([
        PosColumn(text: 'Sisa Pembayaran', width: 8),
        PosColumn(
          text: formatRupiah(service.remainingPayment),
          width: 4,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]);
    }
    bytes += generator.row([
      PosColumn(text: 'TOTAL', width: 8, styles: const PosStyles(bold: true)),
      PosColumn(
        text: formatRupiah(service.invoiceTotal),
        width: 4,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);
    bytes += generator.text(
      'Status Pembayaran: ${service.paymentStatus.label}',
    );
    bytes += _footer(generator, settings);
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }

  static Future<List<int>> combinedReceipt({
    required List<CombinedReceiptEntry> entries,
    required StoreSettings settings,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.total);
    var bytes = <int>[];

    bytes += generator.reset();
    bytes += _header(generator, settings);

    for (final line in CombinedReceiptDocument.linesFromEntries(entries)) {
      final amount = line.amount;
      if (line.isSeparator) {
        bytes += _divider(generator);
      } else if (amount == null) {
        bytes += generator.text(line.text);
      } else {
        bytes += generator.row([
          PosColumn(text: line.text, width: 8),
          PosColumn(
            text: formatRupiah(amount),
            width: 4,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]);
      }
    }

    bytes += _divider(generator);
    bytes += generator.row([
      PosColumn(text: 'TOTAL', width: 8, styles: const PosStyles(bold: true)),
      PosColumn(
        text: formatRupiah(total),
        width: 4,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);
    bytes += _footer(generator, settings);
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }

  static Future<List<int>> phoneReceipt({
    required PhoneStockItem phone,
    required StoreSettings settings,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    var bytes = <int>[];

    bytes += generator.reset();
    bytes += _header(generator, settings);
    bytes += generator.text(
      'STRUK PENJUALAN HP',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    );
    bytes += generator.text(
      'Kode: ${phone.phoneCode.isEmpty ? phone.id : phone.phoneCode}',
      styles: const PosStyles(align: PosAlign.center),
    );
    if (phone.saleDate != null) {
      bytes += generator.text(
        formatShortDateTime(phone.saleDate!),
        styles: const PosStyles(align: PosAlign.center),
      );
    }
    bytes += _divider(generator);

    if (phone.buyerName.trim().isNotEmpty) {
      bytes += generator.text('Pembeli: ${phone.buyerName.trim()}');
    }
    bytes += generator.text('HP: ${phone.deviceName}');
    if (phone.condition.trim().isNotEmpty) {
      bytes += generator.text('Kondisi: ${phone.condition.trim()}');
    }
    bytes += _divider(generator);
    bytes += generator.row([
      PosColumn(
        text: 'Harga Jual',
        width: 8,
        styles: const PosStyles(bold: true),
      ),
      PosColumn(
        text: formatRupiah(phone.targetOrSellingPrice ?? 0),
        width: 4,
        styles: const PosStyles(align: PosAlign.right, bold: true),
      ),
    ]);
    bytes += generator.text('Metode: Tunai');
    bytes += _footer(generator, settings);
    bytes += generator.text(
      'Barang yang sudah dibeli tidak dapat dikembalikan.',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }

  static List<int> _header(Generator generator, StoreSettings settings) {
    var bytes = <int>[];
    if (settings.showLogo && settings.logoPath.trim().isNotEmpty) {
      try {
        final file = File(settings.logoPath);
        if (file.existsSync()) {
          final decoded = img.decodeImage(file.readAsBytesSync());
          if (decoded != null) {
            bytes += generator.imageRaster(img.copyResize(decoded, width: 384));
            bytes += generator.feed(1);
          }
        }
      } catch (_) {
        // Continue printing text if the logo file is invalid or unavailable.
      }
    }
    bytes += generator.text(
      settings.storeName,
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );
    if (settings.address.trim().isNotEmpty) {
      bytes += generator.text(
        settings.address.trim(),
        styles: const PosStyles(align: PosAlign.center),
      );
    }
    if (settings.whatsapp.trim().isNotEmpty) {
      bytes += generator.text(
        'WA: ${settings.whatsapp.trim()}',
        styles: const PosStyles(align: PosAlign.center),
      );
    }
    return bytes;
  }

  static List<int> _footer(Generator generator, StoreSettings settings) {
    var bytes = <int>[];
    bytes += _divider(generator);
    if (settings.closingMessage.trim().isNotEmpty) {
      bytes += generator.text(
        settings.closingMessage.trim(),
        styles: const PosStyles(align: PosAlign.center),
      );
    }
    return bytes;
  }

  static List<int> _divider(Generator generator) {
    var bytes = <int>[];
    bytes += generator.text(
      '-' * 32,
      styles: const PosStyles(align: PosAlign.center),
    );
    return bytes;
  }
}
