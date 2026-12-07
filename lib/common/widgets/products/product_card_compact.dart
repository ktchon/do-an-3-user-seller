import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/styles/shadows.dart';
import 'package:shop_app/common/widgets/text/brand_title_text_with_verified_icon.dart';
import 'package:shop_app/common/widgets/text/product_price_text.dart';
import 'package:shop_app/common/widgets/text/product_title_text.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/screens/product-details/product_detail.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/sizes.dart';
import 'package:shop_app/utils/helpers/emulator_helper.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class ProductCardCompact extends StatelessWidget {
  const ProductCardCompact({
    super.key,
    required this.product,
    this.width = 128,
    this.imageHeight = 96,
    this.isStore = false,
  });

  final ProductModel product;
  final double width;
  final double imageHeight;
  final bool isStore;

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
    final compactRadius = TSizes.productImageRadius * 0.75;

    final infoContent = Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: isStore ? MainAxisAlignment.start : MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ProductTitleText(text: product.title, smallSize: true, maxLines: 1),
              const SizedBox(height: 2),
              BrandTitleWithVerifiedIcon(
                title: product.brand?.name ?? '',
                maxLines: 1,
                product: product,
              ),
            ],
          ),
          if (!isStore) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (salePercentage != null)
                    ProductPriceText(price: originalPrice, isLarge: false, lineThrough: true),
                  ProductPriceText(price: displayPrice, isLarge: true, isCompact: true),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return GestureDetector(
      onTap: () => Get.to(
        () => ProductDetail(product: product),
        preventDuplicates: false,
        transition: Transition.fadeIn,
        duration: const Duration(milliseconds: 300),
      ),
      child: Container(
        width: width,
        decoration: BoxDecoration(
          boxShadow: [ShadowStyle.verticalProductShadow],
          borderRadius: BorderRadius.circular(compactRadius),
          color: dark ? TColors.darkerGrey : TColors.white,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ảnh + badge giảm giá
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(compactRadius),
                    topRight: Radius.circular(compactRadius),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: imageHeight,
                    child: Image.network(
                      fixedImageUrl,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (context, error, stackTrace) =>
                          const Center(child: Icon(Icons.error_outline, size: 24)),
                    ),
                  ),
                ),
                if (!isStore && salePercentage != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.yellowAccent.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$salePercentage%',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            // Khi isStore = true: không dùng Expanded để card co khít theo nội dung
            if (isStore) infoContent else Expanded(child: infoContent),
          ],
        ),
      ),
    );
  }
}
