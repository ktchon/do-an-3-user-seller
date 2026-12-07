import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ProductPriceText extends StatelessWidget {
  const ProductPriceText({
    required this.price,
    this.currencySign = 'đ',
    this.isLarge = true,
    this.lineThrough = false,
    this.maxLines = 1,
    super.key,
    this.isCompact = false,
    this.isProductDetail = false,
  });

  final num price;
  final String currencySign;

  final bool lineThrough, isLarge, isCompact, isProductDetail;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    // Format theo chuẩn Việt Nam
    final formattedPrice = NumberFormat('#,###', 'vi_VN').format(price);

    return Text(
      '$formattedPrice$currencySign',
      style: isProductDetail
          ? isLarge
                ? Theme.of(context).textTheme.headlineMedium!.apply(
                    color: Colors.red,
                    decoration: lineThrough ? TextDecoration.lineThrough : null,
                  )
                : Theme.of(context).textTheme.headlineMedium!.apply(
                    color: Colors.grey,
                    decoration: lineThrough ? TextDecoration.lineThrough : null,
                  )
          : isLarge
          ? isCompact
                ? Theme.of(context).textTheme.labelMedium!.apply(
                    color: Colors.red,
                    decoration: lineThrough ? TextDecoration.lineThrough : null,
                  )
                : Theme.of(context).textTheme.labelLarge!.apply(
                    color: Colors.red,
                    decoration: lineThrough ? TextDecoration.lineThrough : null,
                  )
          : isCompact
          ? Theme.of(context).textTheme.labelLarge!.apply(
              color: Colors.grey,
              decoration: lineThrough ? TextDecoration.lineThrough : null,
            )
          : Theme.of(context).textTheme.labelMedium!.apply(
              color: Colors.grey,
              decoration: lineThrough ? TextDecoration.lineThrough : null,
            ),
      overflow: TextOverflow.ellipsis,
      maxLines: maxLines,
    );
  }
}
