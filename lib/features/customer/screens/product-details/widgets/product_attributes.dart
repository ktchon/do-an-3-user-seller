import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:readmore/readmore.dart';

import 'package:shop_app/common/widgets/chips/choice_chip_atribute.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/rounded_container.dart';
import 'package:shop_app/common/widgets/text/brand_title_text.dart';
import 'package:shop_app/common/widgets/text/product_price_text.dart';
import 'package:shop_app/common/widgets/text/section_heading.dart';
import 'package:shop_app/features/customer/controllers/products/variation_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class ProductAttributes extends StatelessWidget {
  const ProductAttributes({super.key, required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<VariationController>(tag: product.id);
    final attributes = product.productAttributes ?? [];
    final variations = product.productVariations ?? [];

    if (attributes.isEmpty || variations.isEmpty) {
      return const SizedBox.shrink();
    }

    return Obx(() {
      final selectedVariation = controller.selectedVariation.value;
      final hasSelectedVariation = selectedVariation.id.isNotEmpty;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Thông tin biến thể được chọn.
          if (hasSelectedVariation)
            RoundedContainer(
              padding: const EdgeInsets.all(16),
              backgroundColor: TColors.secondaryBackground,
              borderColor: Colors.black,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BrandTitleText(title: 'Mẫu đã chọn: ', brandTextSize: TextSizes.large),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Giá biến thể.
                            Row(
                              children: [
                                const BrandTitleText(title: 'Giá: '),
                                if (selectedVariation.salePrice > 0 &&
                                    selectedVariation.salePrice < selectedVariation.price) ...[
                                  Flexible(
                                    child: ProductPriceText(
                                      price: selectedVariation.price,
                                      lineThrough: true,
                                      isLarge: false,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Flexible(
                                  child: ProductPriceText(price: controller.getVariationPrice()),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),

                            // Tồn kho biến thể.
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const BrandTitleText(title: 'Trạng thái: '),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    controller.variationStockStatus.value.isEmpty
                                        ? 'Chưa xác định'
                                        : controller.variationStockStatus.value,
                                    style: TextStyle(
                                      color:
                                          controller.variationStockStatus.value.contains('Còn hàng')
                                          ? Colors.green
                                          : controller.variationStockStatus.value.contains(
                                              'Hết hàng',
                                            )
                                          ? Colors.red
                                          : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // Mô tả biến thể.
                  if ((selectedVariation.description ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ReadMoreText(
                      selectedVariation.description!,
                      trimCollapsedText: 'Đọc thêm',
                      trimExpandedText: 'Thu gọn',
                      trimLines: 2,
                      trimMode: TrimMode.Line,
                      style: const TextStyle(color: Colors.black),
                      moreStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      lessStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 12),

          // Danh sách thuộc tính: màu sắc, kích thước...
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: attributes.map((attribute) {
              final attributeName = attribute.name ?? '';
              final attributeValues = attribute.values ?? [];

              if (attributeName.isEmpty || attributeValues.isEmpty) {
                return const SizedBox.shrink();
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeading(
                    textTitle: attributeName,
                    showActionButton: false,
                    textColor: THelperFunctions.isDarkMode(context) ? Colors.white : Colors.black,
                  ),

                  const SizedBox(height: 10),

                  Obx(() {
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: attributeValues.map((attributeValue) {
                        final isSelected =
                            controller.selectedAttributes[attributeName] == attributeValue;

                        final availableValues = controller.getAttributesAvailabilityInVariation(
                          product.productVariations ?? [],
                          attributeName,
                        );

                        final isAvailable = availableValues.contains(attributeValue);
                        return ChoiceChipAttribute(
                          text: attributeValue,
                          selected: isSelected,
                          onSelected: isAvailable
                              ? (selected) {
                                  if (selected) {
                                    controller.onAttributeSelected(
                                      product,
                                      attributeName,
                                      attributeValue,
                                    );
                                  } else {
                                    controller.onAttributeDeselected(product, attributeName);
                                  }
                                }
                              : null,
                        );
                      }).toList(),
                    );
                  }),

                  const SizedBox(height: 12),
                ],
              );
            }).toList(),
          ),
        ],
      );
    });
  }
}
