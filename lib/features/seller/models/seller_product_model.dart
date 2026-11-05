import 'package:cloud_firestore/cloud_firestore.dart';

class SellerProductBrand {
  final String id;
  final String name;
  final String image;
  final bool isFeatured;
  final int productsCount;
  final String categoryId;

  const SellerProductBrand({
    required this.id,
    required this.name,
    this.image = '',
    this.isFeatured = false,
    this.productsCount = 0,
    this.categoryId = '',
  });

  factory SellerProductBrand.fromMap(Map<String, dynamic> map) {
    return SellerProductBrand(
      id: (map['Id'] ?? map['id'] ?? '').toString(),
      name: (map['Name'] ?? map['name'] ?? '').toString(),
      image: (map['Image'] ?? map['image'] ?? '').toString(),
      isFeatured: _boolValue(map['IsFeatured'] ?? map['isFeatured']),
      productsCount: _intValue(map['ProductsCount'] ?? map['productsCount']),
      categoryId: (map['CategoryId'] ?? map['categoryId'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toLegacyMap() => {
    'Id': id,
    'Name': name,
    'Image': image,
    'IsFeatured': isFeatured,
    'ProductsCount': productsCount,
    if (categoryId.isNotEmpty) 'CategoryId': categoryId,
  };

  static bool _boolValue(dynamic value) => value == true || value == 1;

  static int _intValue(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Một thuộc tính phân loại, ví dụ Color: [White, Black].
class SellerProductAttribute {
  final String name;
  final List<String> values;

  const SellerProductAttribute({required this.name, required this.values});

  Map<String, dynamic> toLegacyMap() => {'Name': name, 'Values': values};

  factory SellerProductAttribute.fromMap(Map<String, dynamic> map) {
    final rawValues = map['Values'] ?? map['values'];

    return SellerProductAttribute(
      name: (map['Name'] ?? map['name'] ?? '').toString(),
      values: rawValues is Iterable
          ? rawValues.map((value) => value.toString()).toList()
          : const [],
    );
  }
}

/// Một biến thể, ví dụ giày màu trắng size M.
class SellerProductVariation {
  final String id;
  final Map<String, String> attributeValues;
  final String image;
  final String sku;
  final double price;
  final double salePrice;
  final int stock;
  final int sold;

  const SellerProductVariation({
    required this.id,
    required this.attributeValues,
    this.image = '',
    this.sku = '',
    required this.price,
    this.salePrice = 0,
    this.stock = 0,
    this.sold = 0,
  });

  Map<String, dynamic> toLegacyMap() => {
    'Id': id,
    'AttributeValues': attributeValues,
    'Image': image,
    if (sku.trim().isNotEmpty) 'SKU': sku.trim(),
    'Price': price,
    'SalePrice': salePrice,
    'Stock': stock,
    'Sold': sold,
  };

  factory SellerProductVariation.fromMap(Map<String, dynamic> map) {
    final rawAttributes = map['AttributeValues'] ?? map['attributeValues'];
    final attributes = <String, String>{};

    if (rawAttributes is Map) {
      rawAttributes.forEach((key, value) {
        attributes[key.toString()] = value.toString();
      });
    }

    return SellerProductVariation(
      id: (map['Id'] ?? map['id'] ?? '').toString(),
      attributeValues: attributes,
      image: (map['Image'] ?? map['image'] ?? '').toString(),
      sku: (map['SKU'] ?? map['sku'] ?? '').toString(),
      price: _doubleValue(map['Price'] ?? map['price']),
      salePrice: _doubleValue(map['SalePrice'] ?? map['salePrice']),
      stock: _intValue(map['Stock'] ?? map['stock']),
      sold: _intValue(map['Sold'] ?? map['sold']),
    );
  }

  static double _doubleValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _intValue(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class SellerProductModel {
  final String id;
  final String shopId;

  final String title;
  final String searchName;
  final String description;
  final String sku;

  final double price;
  final double salePrice;
  final int stock;
  final int sold;

  final String thumbnail;
  final List<String> images;

  final String categoryId;
  final SellerProductBrand? brand;

  /// Chỉ lưu "single" hoặc "variable" trong model.
  /// Khi ghi Firestore sẽ chuyển thành ProductType.single/variable.
  final String productType;

  final List<SellerProductAttribute> productAttributes;
  final List<SellerProductVariation> productVariations;
  final List<String> complementaryProductIds;

  final bool isFeatured;
  final String approvalStatus;
  final bool isActive;
  final String rejectionReason;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SellerProductModel({
    required this.id,
    required this.shopId,
    required this.title,
    this.searchName = '',
    this.description = '',
    this.sku = '',
    this.price = 0,
    this.salePrice = 0,
    this.stock = 0,
    this.sold = 0,
    this.thumbnail = '',
    this.images = const [],
    this.categoryId = '',
    this.brand,
    this.productType = 'single',
    this.productAttributes = const [],
    this.productVariations = const [],
    this.complementaryProductIds = const [],
    this.isFeatured = false,
    this.approvalStatus = 'PENDING',
    this.isActive = true,
    this.rejectionReason = '',
    this.createdAt,
    this.updatedAt,
  });

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _toBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;

    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case '1':
          return true;
        case 'false':
        case '0':
          return false;
      }
    }

    return fallback;
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static List<String> _toStringList(dynamic value) {
    if (value is! Iterable) return const [];
    return value.where((item) => item != null).map((item) => item.toString()).toList();
  }

  static String _normalizeProductType(dynamic value) {
    final raw = (value ?? 'single').toString().trim();
    final normalized = raw.startsWith('ProductType.') ? raw.substring('ProductType.'.length) : raw;

    return normalized.toLowerCase() == 'variable' ? 'variable' : 'single';
  }

  factory SellerProductModel.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawBrand = map['Brand'] ?? map['brand'];

    final rawAttributes = map['ProductAttributes'] ?? map['productAttributes'];
    final rawVariations = map['ProductVariations'] ?? map['productVariations'];

    return SellerProductModel(
      id: id,
      shopId: (map['shopId'] ?? '').toString(),
      title: (map['Title'] ?? map['title'] ?? '').toString(),
      searchName: (map['SearchName'] ?? map['searchName'] ?? '').toString(),
      description: (map['Description'] ?? map['description'] ?? '').toString(),
      sku: (map['SKU'] ?? map['sku'] ?? '').toString(),
      price: _toDouble(map['Price'] ?? map['price']),
      salePrice: _toDouble(map['SalePrice'] ?? map['salePrice']),
      stock: _toInt(map['Stock'] ?? map['stock']),
      sold: _toInt(map['Sold'] ?? map['sold']),
      thumbnail: (map['Thumbnail'] ?? map['thumbnail'] ?? '').toString(),
      images: _toStringList(map['Images'] ?? map['images']),
      categoryId: (map['CategoryId'] ?? map['categoryId'] ?? '').toString(),
      brand: rawBrand is Map
          ? SellerProductBrand.fromMap(Map<String, dynamic>.from(rawBrand))
          : null,
      productType: _normalizeProductType(map['ProductType'] ?? map['productType']),
      productAttributes: rawAttributes is Iterable
          ? rawAttributes
                .whereType<Map>()
                .map((item) => SellerProductAttribute.fromMap(Map<String, dynamic>.from(item)))
                .toList()
          : const [],
      productVariations: rawVariations is Iterable
          ? rawVariations
                .whereType<Map>()
                .map((item) => SellerProductVariation.fromMap(Map<String, dynamic>.from(item)))
                .toList()
          : const [],
      complementaryProductIds: _toStringList(map['complementaryProductIds']),
      isFeatured: _toBool(map['IsFeatured'] ?? map['isFeatured']),
      approvalStatus: (map['approvalStatus'] ?? map['status'] ?? '').toString(),
      isActive: _toBool(map['isActive'], fallback: true),
      rejectionReason: (map['rejectionReason'] ?? '').toString(),
      createdAt: _toDateTime(map['createdAt'] ?? map['date']),
      updatedAt: _toDateTime(map['updatedAt']),
    );
  }

  /// Xuất đúng tên trường của schema Products cũ.
  Map<String, dynamic> toMap() {
    final normalizedType = _normalizeProductType(productType);

    return {
      'Title': title.trim(),
      'SearchName': title.trim().toLowerCase(),
      'Description': description.trim(),
      'SKU': sku.trim(),
      'Price': price,
      'SalePrice': salePrice,
      'Stock': stock,
      'Sold': sold,
      'Thumbnail': thumbnail,
      'Images': images,
      'CategoryId': categoryId,
      if (brand != null) 'Brand': brand!.toLegacyMap(),
      'IsFeatured': false,
      'ProductType': 'ProductType.$normalizedType',
      'ProductAttributes': productAttributes.map((attribute) => attribute.toLegacyMap()).toList(),
      'ProductVariations': productVariations.map((variation) => variation.toLegacyMap()).toList(),
      'complementaryProductIds': complementaryProductIds,
    };
  }
}
