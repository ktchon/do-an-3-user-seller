import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/products/share_product_repository.dart';
import 'package:shop_app/features/customer/controllers/products/share_product_controller.dart';
import 'package:shop_app/features/customer/controllers/reviews/review_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/share_product_model.dart';

class RatingAndShare extends StatelessWidget {
  const RatingAndShare({super.key, required this.product, required this.shareProduct});

  final ShareProductModel shareProduct;
  final ProductModel? product;

  @override
  Widget build(BuildContext context) {
    final controller = ShareProductController(ShareProductRepository());
    final controllerReview = ReviewController.instance;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Obx(() {
          final avg = controllerReview.averageRating;
          final total = controllerReview.totalReviews;
          return Row(
            children: [
              Icon(Icons.star, color: Colors.yellow),
              SizedBox(width: 5),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: "$avg", style: Theme.of(context).textTheme.bodyLarge),
                    TextSpan(text: '($total)'),
                  ],
                ),
              ),
              SizedBox(width: 16,),
              Text('Đã bán: ${product?.sold ?? 0}', style: Theme.of(context).textTheme.bodySmall),
            ],
          );
        }),
        IconButton(
          onPressed: () async {
            await controller.share(shareProduct);
          },
          icon: Icon(Icons.share),
        ),
      ],
    );
  }
}
