import 'package:flutter/material.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/circular_container.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/circular_image.dart';
import 'package:shop_app/common/widgets/text/brand_title_text.dart';
import 'package:shop_app/common/widgets/text/brand_title_text_with_verified_icon.dart';
import 'package:shop_app/common/widgets/text/product_price_text.dart';
import 'package:shop_app/common/widgets/text/product_title_text.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class ProductMetaData extends StatelessWidget {
  const ProductMetaData({super.key, required this.product});

  final ProductModel product;

  String _normalizedProductType(String value) {
    return value.trim().toLowerCase().replaceFirst('producttype.', '');
  }

  bool get _isSingleProduct => _normalizedProductType(product.productType) == 'single';

  bool get _isVariableProduct => _normalizedProductType(product.productType) == 'variable';

  double _effectivePrice(dynamic variation) {
    final price = (variation.price as num?)?.toDouble() ?? 0;
    final salePrice = (variation.salePrice as num?)?.toDouble() ?? 0;

    if (salePrice > 0 && salePrice < price) {
      return salePrice;
    }

    return price;
  }

  double _variationOriginalPrice(dynamic variation) {
    final price = (variation.price as num?)?.toDouble() ?? 0;
    final salePrice = (variation.salePrice as num?)?.toDouble() ?? 0;

    return salePrice > 0 && salePrice < price ? price : _effectivePrice(variation);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ProductController.instance;
    final variations = product.productVariations ?? [];

    final displayStock = _isVariableProduct && variations.isNotEmpty
        ? variations.fold<int>(0, (total, variation) => total + variation.stock)
        : product.stock;

    // Giá hiển thị và phần trăm giảm giá của sản phẩm đơn.
    final singleSaleIsValid = product.salePrice > 0 && product.salePrice < product.price;

    final singleSalePercentage = singleSaleIsValid
        ? controller.calculateSalePercentage(product.price, product.salePrice)
        : null;

    // Tìm biến thể có giá bán thực tế thấp nhất.
    dynamic cheapestVariation;
    dynamic mostExpensiveVariation;

    if (variations.isNotEmpty) {
      cheapestVariation = variations.first;
      mostExpensiveVariation = variations.first;

      for (final variation in variations.skip(1)) {
        if (_effectivePrice(variation) < _effectivePrice(cheapestVariation)) {
          cheapestVariation = variation;
        }

        if (_effectivePrice(variation) > _effectivePrice(mostExpensiveVariation)) {
          mostExpensiveVariation = variation;
        }
      }
    }

    final variableSaleIsValid =
        cheapestVariation != null &&
        _variationOriginalPrice(cheapestVariation) > _effectivePrice(cheapestVariation);

    final variableSalePercentage = variableSaleIsValid
        ? controller.calculateSalePercentage(
            _variationOriginalPrice(cheapestVariation),
            _effectivePrice(cheapestVariation),
          )
        : null;

    final salePercentage = _isSingleProduct
        ? singleSalePercentage
        : _isVariableProduct
        ? variableSalePercentage
        : null;

    final lowestVariablePrice = cheapestVariation == null
        ? product.price
        : _effectivePrice(cheapestVariation);

    final highestVariablePrice = mostExpensiveVariation == null
        ? product.price
        : _effectivePrice(mostExpensiveVariation);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Giá và phần trăm khuyến mãi.
        Row(
          children: [
            if (salePercentage != null)
              CircularContainer(
                height: 28,
                width: 50,
                radius: 10,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                backgroundColor: Colors.yellowAccent.withValues(alpha: 0.8),
                child: Center(
                  child: Text(
                    '$salePercentage%',
                    style: Theme.of(context).textTheme.labelLarge!.apply(color: Colors.black),
                  ),
                ),
              ),

            if (salePercentage != null) const SizedBox(width: 8),

            if (_isSingleProduct) ...[
              if (singleSaleIsValid)
                ProductPriceText(
                  isProductDetail: true,
                  price: product.price,
                  lineThrough: true,
                  isLarge: false,
                ),
              if (singleSaleIsValid) const SizedBox(width: 8),
              ProductPriceText(
                isProductDetail: true,
                price: singleSaleIsValid ? controller.getProductPrice(product) : product.price,
              ),
            ] else if (_isVariableProduct) ...[
              if (variations.isEmpty)
                ProductPriceText(isProductDetail: true, price: product.price)
              else ...[
                ProductPriceText(isProductDetail: true, price: lowestVariablePrice),
                if (highestVariablePrice > lowestVariablePrice) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text('-', style: TextStyle(fontSize: 24, color: Colors.red)),
                  ),
                  ProductPriceText(isProductDetail: true, price: highestVariablePrice),
                ],
              ],
            ] else
              ProductPriceText(isProductDetail: true, price: product.price),
          ],
        ),

        const SizedBox(height: 10),

        // Tên sản phẩm.
        Row(
          children: [Expanded(child: ProductTitleText(text: product.title, smallSize: false))],
        ),

        const SizedBox(height: 10),

        // Trạng thái tồn kho tổng thể của sản phẩm.
        Row(
          children: [
            BrandTitleText(title: 'Trạng thái: '),
            const SizedBox(width: 4),
            Text(
              controller.getProductStockStatus(displayStock),
              style: Theme.of(
                context,
              ).textTheme.titleMedium!.apply(color: displayStock > 0 ? Colors.green : Colors.red),
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Thương hiệu.
        Row(
          children: [
            CircularImage(
              isNetworkImage: true,
              width: 40,
              height: 40,
              image: product.brand?.image ?? '',
              overlayColor: THelperFunctions.isDarkMode(context) ? Colors.white : Colors.black,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BrandTitleWithVerifiedIcon(isCard: true, title: product.brand?.name ?? ''),
            ),
          ],
        ),
      ],
    );
  }
}
