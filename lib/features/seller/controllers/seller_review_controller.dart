import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/seller/repositories/seller_review_repository.dart';

class SellerReviewController extends GetxController {
  static SellerReviewController get instance => Get.find<SellerReviewController>();

  final SellerReviewRepository _repository = SellerReviewRepository();

  final Rxn<SellerReviewShop> shop = Rxn<SellerReviewShop>();
  final RxList<SellerReviewItem> reviews = <SellerReviewItem>[].obs;

  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxString errorMessage = ''.obs;

  /// Số đánh giá mới Seller chưa xem.
  final RxInt unreadReviewCount = 0.obs;

  StreamSubscription<int>? _unreadReviewSubscription;

  /// Số đánh giá chưa có phản hồi.
  /// Giữ lại để không làm mất nghiệp vụ cũ.
  int get pendingReplyCount => reviews.where((item) => item.review.sellerReply == null).length;

  @override
  void onInit() {
    super.onInit();
    loadReviews();
  }

  @override
  void onClose() {
    _unreadReviewSubscription?.cancel();
    super.onClose();
  }

  void _listenUnreadReviews(String shopId) {
    _unreadReviewSubscription?.cancel();

    _unreadReviewSubscription = _repository
        .watchUnreadReviewCount(shopId)
        .listen(
          (count) {
            unreadReviewCount.value = count;
          },
          onError: (error) {
            debugPrint('[SellerReviewController] Unread stream error: $error');
          },
        );
  }

  Future<void> loadReviews() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final currentShop = await _repository.getOwnedActiveShop();
      shop.value = currentShop;

      _listenUnreadReviews(currentShop.id);

      final data = await _repository.getReviewsForShop(currentShop.id);
      reviews.assignAll(data);
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Bad state: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  /// Gọi khi Seller mở màn hình danh sách đánh giá.
  Future<void> markUnreadReviewsAsViewed() async {
    final currentShop = shop.value;

    if (currentShop == null) {
      await loadReviews();
    }

    final resolvedShop = shop.value;
    if (resolvedShop == null) {
      throw StateError('Chưa xác định được cửa hàng.');
    }

    await _repository.markUnreadReviewsAsViewed(resolvedShop.id);
  }

  Future<void> saveReply(SellerReviewItem item, String content) async {
    final currentShop = shop.value;
    if (currentShop == null) {
      throw StateError('Chưa xác định được cửa hàng.');
    }

    try {
      isSubmitting.value = true;

      await _repository.saveReply(
        shopId: currentShop.id,
        shopName: currentShop.name,
        shopLogo: currentShop.logo,
        reviewId: item.review.id,
        productId: item.review.productId,
        comment: content,
      );

      await loadReviews();
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> deleteReply(SellerReviewItem item) async {
    final currentShop = shop.value;
    if (currentShop == null) {
      throw StateError('Chưa xác định được cửa hàng.');
    }

    await _repository.deleteReply(shopId: currentShop.id, reviewId: item.review.id);

    await loadReviews();
  }

  Future<void> reportReview(SellerReviewItem item, String reason) async {
    final currentShop = shop.value;
    if (currentShop == null) {
      throw StateError('Chưa xác định được cửa hàng.');
    }

    await _repository.reportReview(
      shopId: currentShop.id,
      reviewId: item.review.id,
      productId: item.review.productId,
      reason: reason,
    );
  }
}
