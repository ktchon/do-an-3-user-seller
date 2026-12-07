import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/screens/checkout/checkout.dart';
import 'package:shop_app/features/customer/screens/product-details/product_detail.dart';

class ChatProductCard extends StatelessWidget {
  const ChatProductCard({
    super.key,
    required this.product,
    this.header = 'Sản phẩm đang được tư vấn',
    this.showPurchaseActions = true,
  });

  final ProductModel product;
  final String header;
  final bool showPurchaseActions;

  bool get _isVariable {
    final type = product.productType.trim().toLowerCase().replaceFirst('producttype.', '');

    return type == 'variable';
  }

  bool get _isAvailable {
    if (!product.isActive) return false;

    if (_isVariable) {
      return (product.productVariations ?? []).any((item) => item.stock > 0);
    }

    return product.stock > 0;
  }

  double _effectivePrice(double price, double salePrice) {
    return salePrice > 0 && salePrice < price ? salePrice : price;
  }

  List<double> get _variationPrices {
    final variations = product.productVariations ?? [];

    return variations
        .where((item) => item.stock > 0)
        .map((item) => _effectivePrice(item.price, item.salePrice))
        .toList()
      ..sort();
  }

  double get _displayPrice {
    if (_isVariable && _variationPrices.isNotEmpty) {
      return _variationPrices.first;
    }

    return _effectivePrice(product.price, product.salePrice);
  }

  String _formatPrice(double value) {
    return NumberFormat('#,##0', 'vi_VN').format(value);
  }

  String get _priceLabel {
    if (_isVariable && _variationPrices.length > 1) {
      final min = _variationPrices.first;
      final max = _variationPrices.last;

      if (min != max) {
        return '${_formatPrice(min)} – ${_formatPrice(max)} đ';
      }
    }

    return '${_formatPrice(_displayPrice)} đ';
  }

  String get _imageUrl => product.thumbnail.trim();

  Future<void> _openProduct() async {
    await Get.to(() => ProductDetail(product: product));
  }

  Future<void> _addToCart() async {
    if (!_isAvailable) return;

    if (_isVariable) {
      await _openProduct();
      return;
    }

    final cartController = Get.isRegistered<CartController>()
        ? Get.find<CartController>()
        : Get.put(CartController());

    cartController.productQuantityInCart.value = 1;
    cartController.addToCart(product);
  }

  Future<void> _buyNow() async {
    if (!_isAvailable) return;

    if (_isVariable) {
      await _openProduct();
      return;
    }

    final cartController = Get.isRegistered<CartController>()
        ? Get.find<CartController>()
        : Get.put(CartController());

    cartController.productQuantityInCart.value = 1;
    cartController.buyNow(product);

    final isCorrectItem =
        cartController.buyNowItems.length == 1 &&
        cartController.buyNowItems.first.productId == product.id;

    if (cartController.isBuyNow.value && isCorrectItem) {
      Get.to(() => const CheckoutScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final oldPrice = product.price;
    final hasSale = !_isVariable && product.salePrice > 0 && product.salePrice < oldPrice;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shopping_bag_outlined, size: 16, color: Color(0xFF16A34A)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF16A34A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _openProduct,
            borderRadius: BorderRadius.circular(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _imageUrl.isNotEmpty
                      ? Image.network(
                          _imageUrl,
                          width: 104,
                          height: 104,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _imagePlaceholder(),
                        )
                      : _imagePlaceholder(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.title.isEmpty ? 'Sản phẩm' : product.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF202124),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _priceLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                      if (hasSale) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${_formatPrice(oldPrice)} đ',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Text(
                        'Đã bán: ${product.sold}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _isVariable ? 'Có phân loại sản phẩm' : 'Tồn kho: ${product.stock}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (product.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              product.description.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.4, color: Colors.grey.shade700),
            ),
          ],
          const SizedBox(height: 12),
          if (showPurchaseActions)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isAvailable ? _addToCart : null,
                    icon: const Icon(Icons.add_shopping_cart, size: 17),
                    label: Text(_isVariable ? 'Chọn phân loại' : 'Thêm vào giỏ'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF16A34A),
                      side: const BorderSide(color: Color(0xFF16A34A)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isAvailable ? _buyNow : null,
                    icon: const Icon(Icons.shopping_bag_outlined, size: 17),
                    label: const Text('Mua ngay'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          if (!_isAvailable) ...[
            const SizedBox(height: 7),
            const Center(
              child: Text(
                'Sản phẩm hiện đã hết hàng hoặc không khả dụng',
                style: TextStyle(color: Color(0xFFDC2626), fontSize: 11),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 104,
      height: 104,
      color: const Color(0xFFF3F4F6),
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, size: 30, color: Colors.grey),
    );
  }
}
