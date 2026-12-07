import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shop_app/features/customer/models/brand_model.dart';
import 'package:shop_app/features/customer/models/product_attribute_model.dart';
import 'package:shop_app/features/customer/models/product_variation_model.dart';

class ProductModel {
  final String id;

  String sku;
  String title;
  int stock;
  double price;
  double salePrice;
  bool isFeatured;

  String thumbnail;
  List<String> images;

  String categoryId;
  String description;
  String productType;
  BrandModel? brand;

  List<ProductAttributeModel>? productAttributes;
  List<ProductVariationModel>? productVariations;

  final List<String> complementaryProductIds;
  final String searchName;

  // ============================================================
  // SELLER DATA - DO AN 3
  // ============================================================

  final String shopId;
  final int sold;
  final String approvalStatus;
  final bool isActive;
  final String rejectionReason;
  final DateTime? date;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  ProductModel({
    required this.id,
    this.sku = '',
    this.title = '',
    this.stock = 0,
    this.price = 0.0,
    this.salePrice = 0.0,
    this.isFeatured = false,
    this.thumbnail = '',
    this.categoryId = '',
    this.description = '',
    this.productType = 'single',
    this.brand,
    this.images = const [],
    this.productAttributes,
    this.productVariations,
    this.complementaryProductIds = const [],
    this.searchName = '',
    this.shopId = '',
    this.sold = 0,
    this.approvalStatus = '',
    this.isActive = true,
    this.rejectionReason = '',
    this.date,
    this.createdAt,
    this.updatedAt,
  });

  // ============================================================
  // EMPTY MODEL
  // ============================================================

  static ProductModel empty() => ProductModel(id: '');

  // ============================================================
  // DESERIALIZATION
  // Ho tro schema Seller va schema cu
  // ============================================================

  factory ProductModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();

    if (data == null) {
      return ProductModel.empty();
    }

    return ProductModel.fromMap(document.id, data);
  }

  factory ProductModel.fromQuerySnapshot(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    return ProductModel.fromMap(document.id, document.data());
  }

  factory ProductModel.fromMap(String id, Map<String, dynamic> data) {
    final rawBrand = _field(data, 'brand', 'Brand');
    final rawImages = _field(data, 'images', 'Images');
    final rawAttributes = _field(data, 'productAttributes', 'ProductAttributes');
    final rawVariations = _field(data, 'productVariations', 'ProductVariations');

    final rawComplementaryIds = data['complementaryProductIds'];

    final rawDate = _field(data, 'date', 'Date');
    final rawCreatedAt = _field(data, 'createdAt', 'CreatedAt');
    final rawUpdatedAt = _field(data, 'updatedAt', 'UpdatedAt');

    return ProductModel(
      id: id,

      // Basic product fields.
      sku: _toStringValue(_field(data, 'sku', 'SKU')),
      title: _toStringValue(_field(data, 'title', 'Title')),
      stock: _toInt(_field(data, 'stock', 'Stock')),
      price: _toDouble(_field(data, 'price', 'Price')),
      salePrice: _toDouble(_field(data, 'salePrice', 'SalePrice')),
      isFeatured: _toBool(_field(data, 'isFeatured', 'IsFeatured')),

      thumbnail: _toStringValue(_field(data, 'thumbnail', 'Thumbnail')),
      images: _toStringList(rawImages),

      categoryId: _toStringValue(_field(data, 'categoryId', 'CategoryId')),
      description: _toStringValue(_field(data, 'description', 'Description')),
      productType: _normalizeProductType(_field(data, 'productType', 'ProductType')),

      // Brand.
      brand: rawBrand is Map ? BrandModel.fromJson(Map<String, dynamic>.from(rawBrand)) : null,

      // Attributes.
      productAttributes: rawAttributes is List
          ? rawAttributes
                .whereType<Map>()
                .map((item) => ProductAttributeModel.fromJson(Map<String, dynamic>.from(item)))
                .toList()
          : null,

      // Variations.
      productVariations: rawVariations is List
          ? rawVariations
                .whereType<Map>()
                .map((item) => ProductVariationModel.fromJson(Map<String, dynamic>.from(item)))
                .toList()
          : null,

      // Search and complementary products.
      complementaryProductIds: _toStringList(rawComplementaryIds),
      searchName: _toStringValue(_field(data, 'searchName', 'SearchName')),

      // Seller fields.
      shopId: _toStringValue(_field(data, 'shopId', 'ShopId')),
      sold: _toInt(_field(data, 'sold', 'Sold')),
      approvalStatus: _normalizeApprovalStatus(_field(data, 'approvalStatus', 'ApprovalStatus')),
      isActive: _toBool(_field(data, 'isActive', 'IsActive'), fallback: true),
      rejectionReason: _toStringValue(_field(data, 'rejectionReason', 'RejectionReason')),

      // Timestamps.
      date: _toDateTime(rawDate),
      createdAt: _toDateTime(rawCreatedAt),
      updatedAt: _toDateTime(rawUpdatedAt),
    );
  }

  // ============================================================
  // SERIALIZATION
  // Ghi theo schema camelCase cua Do an 3
  // ============================================================

  Map<String, dynamic> toJson() {
    return {
      'sku': sku,
      'title': title,
      'stock': stock,
      'date': _toTimestamp(date),
      'price': price,
      'salePrice': salePrice,
      'isFeatured': isFeatured,
      'categoryId': categoryId,
      'brand': brand?.toJson(),
      'description': description,
      'productType': _normalizeProductType(productType),
      'images': images,
      'thumbnail': thumbnail,
      'productAttributes': productAttributes?.map((item) => item.toJson()).toList() ?? [],
      'productVariations': productVariations?.map((item) => item.toJson()).toList() ?? [],
      'complementaryProductIds': complementaryProductIds,
      'searchName': searchName,
      'shopId': shopId,
      'sold': sold,
      'approvalStatus': approvalStatus.toUpperCase(),
      'isActive': isActive,
      'rejectionReason': rejectionReason,
      'createdAt': _toTimestamp(createdAt),
      'updatedAt': _toTimestamp(updatedAt),
    };
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static Timestamp? _toTimestamp(DateTime? value) {
    return value == null ? null : Timestamp.fromDate(value);
  }

  static double _toDouble(dynamic value, {double fallback = 0.0}) {
    if (value is num) return value.toDouble();

    if (value is String) {
      final parsed = double.tryParse(value.trim());
      if (parsed != null) return parsed;
    }

    return fallback;
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();

    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }

    return fallback;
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

  static String _toStringValue(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    // Ho tro du lieu ngay thang duoi dang ISO 8601.
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }

    return null;
  }

  static List<String> _toStringList(dynamic value) {
    if (value is! List) return const [];

    return value.where((item) => item != null).map((item) => item.toString()).toList();
  }

  static String _normalizeProductType(dynamic value) {
    final raw = (value ?? 'single').toString().trim();

    if (raw.isEmpty) return 'single';

    final normalized = raw
        .replaceFirst(RegExp(r'^ProductType\.', caseSensitive: false), '')
        .toLowerCase();

    switch (normalized) {
      case 'single':
      case 'variable':
        return normalized;
      default:
        return normalized;
    }
  }

  static String _normalizeApprovalStatus(dynamic value) {
    return (value ?? '').toString().trim().toUpperCase();
  }

  /// Lay truong camelCase truoc, neu khong ton tai thi doc truong legacy.
  static dynamic _field(Map<String, dynamic> data, String currentKey, [String? legacyKey]) {
    if (data.containsKey(currentKey)) {
      return data[currentKey];
    }

    if (legacyKey != null && data.containsKey(legacyKey)) {
      return data[legacyKey];
    }

    return null;
  }
}
