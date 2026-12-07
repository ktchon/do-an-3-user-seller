import 'package:flutter/material.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:shop_app/common/widgets/products/rating/rating_indicator.dart';
import 'package:shop_app/features/customer/controllers/reviews/review_controller.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';
import 'package:shop_app/features/customer/screens/product_reviews/widgets/rating_progress_indicator.dart';
import 'package:shop_app/features/customer/screens/product_reviews/widgets/user_review_card.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';
import 'package:shop_app/utils/constants/colors.dart';

class ProductReviewsRating extends StatefulWidget {
  const ProductReviewsRating({super.key, required this.productId, this.reviewId});

  final String productId;
  final String? reviewId;

  @override
  State<ProductReviewsRating> createState() => _ProductReviewsRatingState();
}

class _ProductReviewsRatingState extends State<ProductReviewsRating> {
  final controller = ReviewController.instance;

  final GlobalKey _targetReviewKey = GlobalKey();
  bool _didScrollToTarget = false;

  @override
  void initState() {
    super.initState();
    controller.fetchReviews(widget.productId);
  }

  void _scrollToTargetReview() {
    if (_didScrollToTarget || widget.reviewId == null) return;

    final exists = controller.reviews.any((review) => review.id == widget.reviewId);

    if (!exists) return;

    _didScrollToTarget = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final targetContext = _targetReviewKey.currentContext;

      if (targetContext == null) {
        _didScrollToTarget = false;
        return;
      }

      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
        alignment: 0.15,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = THelperFunctions.isDarkMode(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Đánh giá & Xếp hạng',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium!.apply(color: isDark ? Colors.black : Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Xếp hạng và đánh giá đã được xác minh và đến từ những người sử dụng cùng loại thiết bị mà bạn đang dùng.',
              ),
              const SizedBox(height: 12),

              Obx(() {
                final avg = controller.averageRating;
                final total = controller.totalReviews;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OverallProductRating(controller: controller),
                    const SizedBox(height: 8),
                    CRatingBarIndicator(rating: avg),
                    const SizedBox(height: 4),
                    Text('$total đánh giá', style: Theme.of(context).textTheme.labelSmall),
                  ],
                );
              }),

              const SizedBox(height: 32),

              Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (controller.reviews.isEmpty) {
                  return const Text('Chưa có đánh giá nào');
                }

                // Khi review đã xuất hiện trong stream,
                // lên lịch cuộn đến đúng thẻ đánh giá.
                _scrollToTargetReview();

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: controller.reviews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final review = controller.reviews[index];
                    final isTarget = review.id == widget.reviewId;

                    final reviewCard = UserReviewCard(review: review, item: CartItemModel.empty());

                    if (!isTarget) return reviewCard;

                    return Container(
                      key: _targetReviewKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.65)),
                      ),
                      child: reviewCard,
                    );
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
