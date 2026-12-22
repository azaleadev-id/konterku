class Product {
  const Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.costPrice,
    required this.sellingPrice,
    required this.stock,
    required this.category,
    this.unit = 'pcs',
    this.trackStock = true,
    this.minimumStock = 3,
    this.qrCode,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String barcode;
  final int costPrice;
  final int sellingPrice;
  final int stock;
  final String category;
  final String unit;
  final bool trackStock;
  final int minimumStock;
  final String? qrCode;
  final bool isActive;

  int get profitPerUnit => sellingPrice - costPrice;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      barcode: json['barcode']?.toString() ?? '',
      costPrice: _parseMoney(json['cost_price']),
      sellingPrice: _parseMoney(json['selling_price']),
      stock: _parseInt(json['stock_quantity']),
      category: json['category']?.toString() ?? 'Barang',
      unit: json['unit']?.toString() ?? 'pcs',
      trackStock: _parseBool(json['track_stock']),
      minimumStock: _parseInt(json['minimum_stock'] ?? 3),
      qrCode: json['qr_code']?.toString(),
      isActive: json['is_active'] == null
          ? true
          : _parseBool(json['is_active']),
    );
  }

  Map<String, dynamic> toApiPayload({bool includeCostPrice = true}) {
    return {
      'name': name,
      'category': category,
      if (includeCostPrice) 'cost_price': costPrice,
      'selling_price': sellingPrice,
      'track_stock': trackStock,
      'stock_quantity': stock,
      'minimum_stock': minimumStock,
      'unit': unit,
      'barcode': barcode.trim().isEmpty ? null : barcode.trim(),
      'qr_code': qrCode,
      'is_active': isActive,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    String? barcode,
    int? costPrice,
    int? sellingPrice,
    int? stock,
    String? category,
    String? unit,
    bool? trackStock,
    int? minimumStock,
    String? qrCode,
    bool? isActive,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      barcode: barcode ?? this.barcode,
      costPrice: costPrice ?? this.costPrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      stock: stock ?? this.stock,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      trackStock: trackStock ?? this.trackStock,
      minimumStock: minimumStock ?? this.minimumStock,
      qrCode: qrCode ?? this.qrCode,
      isActive: isActive ?? this.isActive,
    );
  }
}

int _parseMoney(Object? value) {
  if (value is num) {
    return value.round();
  }
  return double.tryParse(value?.toString() ?? '')?.round() ?? 0;
}

int _parseInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _parseBool(Object? value) {
  if (value is bool) {
    return value;
  }
  final normalized = value?.toString().toLowerCase();
  return normalized == '1' || normalized == 'true';
}
