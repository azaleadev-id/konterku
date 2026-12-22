import 'dart:io';

import 'package:pdf/widgets.dart' as pw;

import '../../settings/data/store_settings_repository.dart';

Future<pw.MemoryImage?> loadStoreLogo(StoreSettings settings) async {
  final path = settings.logoPath.trim();
  if (!settings.showLogo || path.isEmpty) return null;

  try {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return pw.MemoryImage(bytes);
  } catch (_) {
    return null;
  }
}

pw.Widget storeLogoWidget(pw.MemoryImage? logo) {
  if (logo == null) return pw.SizedBox.shrink();
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 5),
    child: pw.Center(
      child: pw.Image(logo, width: 70, height: 42, fit: pw.BoxFit.contain),
    ),
  );
}
