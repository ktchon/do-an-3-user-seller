import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/styles/shadows.dart';
import 'package:shop_app/common/widgets/products/cart/add_to_cart_button.dart';
import 'package:shop_app/common/widgets/products/favourite_icon/favourite_icon.dart';
import 'package:shop_app/common/widgets/text/brand_title_text_with_verified_icon.dart';
import 'package:shop_app/common/widgets/text/product_price_text.dart';
import 'package:shop_app/common/widgets/text/product_title_text.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/screens/product-details/product_detail.dart';
import 'package:shop_app/utils/helpers/emulator_helper.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/sizes.dart';

class ProductCardVartical extends StatelessWidget {
  const ProductCardVartical({super.key, required this.product});
  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final controller = ProductController.instance;

    final isVariable = controller.isVariableProduct(product);

    final variations = product.productVariations ?? [];

    // Xác định biến thể có giá bán thực tế thấp nhất.
    final cheapestVariation = variations.isEmpty
        ? null
        : variations.reduce((a, b) {
            final priceA = a.salePrice > 0 && a.salePrice < a.price ? a.salePrice : a.price;

            final priceB = b.salePrice > 0 && b.salePrice < b.price ? b.salePrice : b.price;

            return priceA <= priceB ? a : b;
          });

    final originalPrice = isVariable ? (cheapestVariation?.price ?? product.price) : product.price;

    final effectiveSalePrice = isVariable ? (cheapestVariation?.salePrice ?? 0) : product.salePrice;

    final salePercentage = controller.calculateSalePercentage(originalPrice, effectiveSalePrice);

    final displayPrice = controller.getProductPrice(product);
    final fixedImageUrl = fixEmulatorImageUrl(product.thumbnail);
    final dark = THelperFunctions.isDarkMode(context);

    return GestureDetector(
      onTap: () => Get.to(
        () => ProductDetail(product: product),
        preventDuplicates: false,
        transition: Transition.fadeIn,
        duration: const Duration(milliseconds: 300),
      ),
      child: Container(
        width: 180,
        decoration: BoxDecoration(
          boxShadow: [ShadowStyle.verticalProductShadow],
          borderRadius: BorderRadius.circular(TSizes.productImageRadius),
          color: dark ? TColors.darkerGrey : TColors.white,
        ),
        child: Stack(
          // ← đổi Column thành Stack
          children: [
            Column(
              // ← Column vẫn giữ nguyên bên trong
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ảnh + badge + tim (giữ nguyên)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(TSizes.productImageRadius),
                        topRight: Radius.circular(TSizes.productImageRadius),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 180,
                        child: Image.network(
                          fixedImageUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(child: Icon(Icons.error_outline, size: 40)),
                        ),
                      ),
                    ),
                    if (salePercentage != null)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.yellowAccent.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$salePercentage%',
                            style: Theme.of(
                              context,
                            ).textTheme.labelLarge!.apply(color: Colors.black, fontWeightDelta: 2),
                          ),
                        ),
                      ),
                    Positioned(top: 8, right: 8, child: CFavouriteIcon(productId: product.id)),
                  ],
                ),

                // Thông tin
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProductTitleText(text: product.title),
                      const SizedBox(height: 8),
                      BrandTitleWithVerifiedIcon(
                        title: product.brand?.name ?? '',
                        product: product,
                      ),
                      const SizedBox(height: 6),

                      if (salePercentage != null)
                        ProductPriceText(price: originalPrice, isLarge: false, lineThrough: true),

                      ProductPriceText(price: displayPrice, isLarge: true),
                    ],
                  ),
                ),
              ],
            ),

            // Nút ghim góc phải dưới cùng của card
            Positioned(bottom: 0, right: 0, child: AddToCartButton(product: product)),
          ],
        ),
      ),
    );
  }
}
