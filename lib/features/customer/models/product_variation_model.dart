class ProductVariationModel {
  final String id;
  String sku;
  String image;
  String? description;
  double price;
  double salePrice;
  int stock;
  Map<String, String> attributeValues;

  ProductVariationModel({
    required this.id,
    this.sku = '',
    this.image = '',
    this.description = '',
    this.price = 0.0,
    this.salePrice = 0.0,
    this.stock = 0,
    required this.attributeValues,
  });

  /// Json Format
  Map<String, dynamic> toJson() {
    return {
      'Id': id,
      'Image': image,
      'Description': description,
      'Price': price,
      'SalePrice': salePrice,
      'SKU': sku,
      'Stock': stock,
      'AttributeValues': attributeValues,
    };
  }

  /// Map Json oriented document snapshot from Firebase to Model
  factory ProductVariationModel.fromJson(Map<String, dynamic> document) {
    final data = document;

    if (data.isEmpty) return ProductVariationModel.empty();

    return ProductVariationModel(
      id: (data['Id'] ?? data['id'] ?? '').toString(),
      sku: (data['SKU'] ?? data['sku'] ?? '').toString(),
      image: (data['Image'] ?? data['image'] ?? '').toString(),
      description: (data['Description'] ?? data['description'])?.toString(),
      price: _toDouble(data['Price'] ?? data['price']),
      salePrice: _toDouble(data['SalePrice'] ?? data['salePrice']),
      stock: _toInt(data['Stock'] ?? data['stock']),
      attributeValues: _toStringMap(data['AttributeValues'] ?? data['attributeValues']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static Map<String, String> _toStringMap(dynamic value) {
    if (value is! Map) return {};
    return value.map((key, item) => MapEntry(key.toString(), item?.toString() ?? ''));
  }

  /// Create Empty func for clean code
  static ProductVariationModel empty() => ProductVariationModel(id: '', attributeValues: {});
}
