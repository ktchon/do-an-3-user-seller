class CartItemModel {
  String productId;
  String shopId;
  String title;
  String sku;
  double price;
  String? image;
  int quantity;
  int stock;
  String? variationId;
  String brandName;
  Map<String, String>? selectedVariation;

  CartItemModel({
    required this.productId,
    required this.quantity,
    this.shopId = '',
    this.title = '',
    this.sku = '',
    this.price = 0.0,
    this.image,
    this.stock = 0,
    this.variationId = '',
    this.brandName = '',
    this.selectedVariation,
  });

  static CartItemModel empty() {
    return CartItemModel(productId: '', quantity: 0);
  }

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'shopId': shopId,
      'title': title,
      'sku': sku,
      'price': price,
      'image': image,
      'quantity': quantity,
      'stock': stock,
      'variationId': variationId,
      'brandName': brandName,
      'selectedVariation': selectedVariation,
    };
  }

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    return CartItemModel(
      productId: json['productId'] as String? ?? '',
      shopId: json['shopId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      sku: json['sku'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      image: json['image'] as String?,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      variationId: json['variationId'] as String? ?? '',
      brandName: json['brandName'] as String? ?? '',
      selectedVariation: json['selectedVariation'] != null
          ? Map<String, String>.from(json['selectedVariation'] as Map)
          : null,
    );
  }
}
