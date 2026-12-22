import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';

class StoreSettings {
  const StoreSettings({
    required this.storeName,
    required this.address,
    required this.whatsapp,
    required this.logoPath,
    required this.closingMessage,
    required this.showLogo,
    required this.copyCount,
    required this.printerName,
    required this.printerAddress,
  });

  static const defaults = StoreSettings(
    storeName: 'Ganti nama toko',
    address: '',
    whatsapp: '',
    logoPath: '',
    closingMessage: 'Terima kasih sudah berbelanja.',
    showLogo: false,
    copyCount: 1,
    printerName: '',
    printerAddress: '',
  );

  final String storeName;
  final String address;
  final String whatsapp;
  final String logoPath;
  final String closingMessage;
  final bool showLogo;
  final int copyCount;
  final String printerName;
  final String printerAddress;

  StoreSettings copyWith({
    String? storeName,
    String? address,
    String? whatsapp,
    String? logoPath,
    String? closingMessage,
    bool? showLogo,
    int? copyCount,
    String? printerName,
    String? printerAddress,
  }) {
    return StoreSettings(
      storeName: storeName ?? this.storeName,
      address: address ?? this.address,
      whatsapp: whatsapp ?? this.whatsapp,
      logoPath: logoPath ?? this.logoPath,
      closingMessage: closingMessage ?? this.closingMessage,
      showLogo: showLogo ?? this.showLogo,
      copyCount: copyCount ?? this.copyCount,
      printerName: printerName ?? this.printerName,
      printerAddress: printerAddress ?? this.printerAddress,
    );
  }
}

class StoreSettingsRepository {
  const StoreSettingsRepository();

  static const _storeNameKey = 'store_settings.store_name';
  static const _addressKey = 'store_settings.address';
  static const _whatsappKey = 'store_settings.whatsapp';
  static const _logoPathKey = 'store_settings.logo_path';
  static const _closingMessageKey = 'store_settings.closing_message';
  static const _showLogoKey = 'store_settings.show_logo';
  static const _copyCountKey = 'store_settings.copy_count';
  static const _printerNameKey = 'store_settings.printer_name';
  static const _printerAddressKey = 'store_settings.printer_address';

  Future<StoreSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final defaults = StoreSettings.defaults;
    await _migrateLegacySettings(prefs);
    final scopedKey = _scopedKey;
    final storeNameKey = scopedKey(_storeNameKey);
    String? remoteStoreName;
    try {
      final response = await ApiClient.getJson('/api/store-settings');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        remoteStoreName = data['store_name']?.toString();
      }
    } catch (_) {
      // Keep local settings available while the API is offline.
    }
    final savedStoreName = remoteStoreName?.trim().isNotEmpty == true
        ? remoteStoreName
        : prefs.getString(storeNameKey);
    final normalizedStoreName = savedStoreName?.trim().toLowerCase();
    final storeName =
        normalizedStoreName == 'qq jaya cell' ||
            normalizedStoreName == null ||
            normalizedStoreName.isEmpty
        ? defaults.storeName
        : savedStoreName!.trim();
    if (savedStoreName != null && storeName != savedStoreName) {
      await prefs.setString(storeNameKey, storeName);
    }
    return StoreSettings(
      storeName: storeName,
      address: prefs.getString(scopedKey(_addressKey)) ?? defaults.address,
      whatsapp: prefs.getString(scopedKey(_whatsappKey)) ?? defaults.whatsapp,
      logoPath: prefs.getString(scopedKey(_logoPathKey)) ?? defaults.logoPath,
      closingMessage: _text(
        prefs.getString(scopedKey(_closingMessageKey)),
        defaults.closingMessage,
      ),
      showLogo: prefs.getBool(scopedKey(_showLogoKey)) ?? defaults.showLogo,
      copyCount: _copyCount(prefs.getInt(scopedKey(_copyCountKey))),
      printerName:
          prefs.getString(scopedKey(_printerNameKey)) ?? defaults.printerName,
      printerAddress:
          prefs.getString(scopedKey(_printerAddressKey)) ??
          defaults.printerAddress,
    );
  }

  Future<void> save(StoreSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final scopedKey = _scopedKey;
    await ApiClient.patchJson(
      '/api/store-settings',
      data: {'store_name': settings.storeName.trim()},
    );
    await prefs.setString(scopedKey(_storeNameKey), settings.storeName.trim());
    await prefs.setString(scopedKey(_addressKey), settings.address.trim());
    await prefs.setString(scopedKey(_whatsappKey), settings.whatsapp.trim());
    await prefs.setString(scopedKey(_logoPathKey), settings.logoPath.trim());
    await prefs.setString(
      scopedKey(_closingMessageKey),
      settings.closingMessage.trim(),
    );
    await prefs.setBool(scopedKey(_showLogoKey), settings.showLogo);
    await prefs.setInt(
      scopedKey(_copyCountKey),
      _copyCount(settings.copyCount),
    );
    await prefs.setString(
      scopedKey(_printerNameKey),
      settings.printerName.trim(),
    );
    await prefs.setString(
      scopedKey(_printerAddressKey),
      settings.printerAddress.trim(),
    );
  }

  String Function(String) get _scopedKey {
    final ownerId = ApiClient.currentOwnerId;
    if (ownerId == null || ownerId.isEmpty) return (key) => key;
    return (key) => '$key.owner.$ownerId';
  }

  Future<void> _migrateLegacySettings(SharedPreferences prefs) async {
    final ownerId = ApiClient.currentOwnerId;
    if (ownerId == null || ownerId.isEmpty) return;
    final marker = 'store_settings.owner_migrated.$ownerId';
    if (prefs.getBool(marker) == true) return;

    final scopedKey = _scopedKey;
    for (final key in [
      _storeNameKey,
      _addressKey,
      _whatsappKey,
      _logoPathKey,
      _closingMessageKey,
      _printerNameKey,
      _printerAddressKey,
    ]) {
      final target = scopedKey(key);
      if (!prefs.containsKey(target)) {
        final value = prefs.getString(key);
        if (value != null) await prefs.setString(target, value);
      }
    }
    if (!prefs.containsKey(scopedKey(_showLogoKey))) {
      final value = prefs.getBool(_showLogoKey);
      if (value != null) await prefs.setBool(scopedKey(_showLogoKey), value);
    }
    if (!prefs.containsKey(scopedKey(_copyCountKey))) {
      final value = prefs.getInt(_copyCountKey);
      if (value != null) await prefs.setInt(scopedKey(_copyCountKey), value);
    }
    await prefs.setBool(marker, true);
  }

  static String _text(String? value, String fallback) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static int _copyCount(int? value) {
    if (value == null || value < 1) {
      return 1;
    }
    if (value > 5) {
      return 5;
    }
    return value;
  }
}
