import 'package:flutter/material.dart';
import 'package:shop_app/common/widgets/text/brand_title_text.dart';
import 'package:shop_app/features/customer/models/product_model.dart';

import '../../../utils/constants/colors.dart';
import '../../../utils/constants/enums.dart';
import '../../../utils/constants/sizes.dart';

class BrandTitleWithVerifiedIcon extends StatelessWidget {
  const BrandTitleWithVerifiedIcon({
    super.key,
    this.textColor,
    this.maxLines = 1,
    required this.title,
    this.iconColor = TColors.dashboardAppbarBackground,
    this.textAlign = TextAlign.center,
    this.brandTextSize = TextSizes.small,
    this.product,
    this.isCard = false,
  });

  final String title;
  final int maxLines;
  final Color? textColor, iconColor;
  final TextAlign? textAlign;
  final TextSizes brandTextSize;
  final ProductModel? product;
  final bool isCard;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: BrandTitleText(
                title: title,
                color: textColor,
                maxLines: maxLines,
                textAlign: textAlign,
                brandTextSize: brandTextSize,
              ),
            ),
            const SizedBox(width: TSizes.xs),
            Icon(Icons.verified, color: iconColor, size: TSizes.iconXs),
          ],
        ),

        const SizedBox(height: 1),
        if (isCard == false) ...[
          Text(
            'Đã bán: ${product?.sold ?? 0}',
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
          ),
        ],
      ],
    );
  }
}
