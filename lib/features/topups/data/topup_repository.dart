import '../../sales/data/sale_api_repository.dart';

enum TopupType {
  pulsa('Pulsa'),
  dataPackage('Paket Data'),
  dana('Isi Saldo DANA'),
  transfer('Transfer'),
  cashWithdrawal('Tarik Tunai'),
  tokenElectricity('Token Listrik');

  const TopupType(this.label);

  final String label;
}

class TopupRepository {
  const TopupRepository({SaleApiRepository? saleRepository})
    : _saleRepository = saleRepository ?? const SaleApiRepository();

  final SaleApiRepository _saleRepository;

  Future<SaleSaveResult> createTransaction({
    required TopupType type,
    required String phoneNumber,
    required String provider,
    required String itemName,
    required int costPrice,
    required int sellingPrice,
    String? notes,
    String? tokenNumber,
  }) {
    final cleanPhone = phoneNumber.trim();
    final cleanProvider = provider.trim();
    final cleanItem = itemName.trim();
    final cleanNotes = notes?.trim() ?? '';
    final productName = switch (type) {
      TopupType.pulsa => 'Pulsa $cleanProvider $cleanItem - $cleanPhone',
      TopupType.dataPackage =>
        'Paket Data $cleanProvider $cleanItem - $cleanPhone',
      TopupType.dana => 'Isi Saldo DANA $cleanItem - $cleanPhone',
      TopupType.transfer => 'Transfer $cleanProvider $cleanItem - $cleanPhone',
      TopupType.cashWithdrawal =>
        'Tarik Tunai $cleanProvider $cleanItem - $cleanPhone',
      TopupType.tokenElectricity =>
        'Token Listrik PLN $cleanItem - $cleanPhone',
    };
    final detailNotes = [
      'Jenis: ${type.label}',
      switch (type) {
        TopupType.dana => 'Nomor/akun DANA: $cleanPhone',
        TopupType.transfer => 'Tujuan transfer: $cleanPhone',
        TopupType.cashWithdrawal => 'Sumber tarik tunai: $cleanPhone',
        TopupType.tokenElectricity => 'ID Pelanggan/No. Meter: $cleanPhone',
        _ => 'Nomor: $cleanPhone',
      },
      if (type == TopupType.pulsa ||
          type == TopupType.dataPackage ||
          type == TopupType.tokenElectricity ||
          type == TopupType.transfer ||
          type == TopupType.cashWithdrawal)
        'Provider: $cleanProvider',
      if (type == TopupType.dataPackage) 'Paket: $cleanItem',
      if (type != TopupType.dataPackage) 'Nominal: $cleanItem',
      if (type == TopupType.tokenElectricity &&
          tokenNumber != null &&
          tokenNumber.trim().isNotEmpty)
        'Nomor Token: ${tokenNumber.trim()}',
      if (cleanNotes.isNotEmpty) 'Catatan: $cleanNotes',
    ].join('; ');

    return _saleRepository.createManualSale(
      productName: productName,
      quantity: 1,
      costPrice: costPrice,
      sellingPrice: sellingPrice,
      notes: detailNotes,
    );
  }
}
