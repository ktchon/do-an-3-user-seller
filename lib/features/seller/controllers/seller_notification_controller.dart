import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:shop_app/features/customer/models/notification/notification_model.dart';
import 'package:shop_app/features/seller/repositories/seller_notification_repository.dart';

class SellerNotificationController extends GetxController {
  final SellerNotificationRepository _repository = SellerNotificationRepository();

  final notifications = <AppNotification>[].obs;
  final unreadCount = 0.obs;

  final isLoading = true.obs;
  final errorMessage = ''.obs;

  StreamSubscription<List<AppNotification>>? _notificationSubscription;
  StreamSubscription<int>? _unreadSubscription;

  String? get sellerId => FirebaseAuth.instance.currentUser?.uid;

  @override
  void onInit() {
    super.onInit();
    _listenNotifications();
  }

  void _listenNotifications() {
    final uid = sellerId;

    if (uid == null || uid.isEmpty) {
      isLoading.value = false;
      errorMessage.value = 'Không tìm thấy tài khoản Seller.';
      return;
    }

    _notificationSubscription = _repository
        .watchNotifications(uid)
        .listen(
          (items) {
            notifications.assignAll(items);
            isLoading.value = false;
            errorMessage.value = '';
          },
          onError: (error) {
            isLoading.value = false;
            errorMessage.value = 'Không thể tải thông báo.';
          },
        );

    _unreadSubscription = _repository
        .watchUnreadCount(uid)
        .listen(
          (count) => unreadCount.value = count,
          onError: (error) {
            // Không làm gián đoạn danh sách thông báo.
          },
        );
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _repository.markAsRead(notificationId);

      final index = notifications.indexWhere((item) => item.id == notificationId);

      if (index != -1) {
        notifications[index] = notifications[index].copyWith(isRead: true);
      }
    } catch (error) {
      Get.snackbar(
        'Thông báo',
        'Không thể cập nhật trạng thái đã đọc.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> markAllAsRead() async {
    final uid = sellerId;

    if (uid == null || unreadCount.value == 0) return;

    try {
      await _repository.markAllAsRead(uid);

      notifications.assignAll(notifications.map((item) => item.copyWith(isRead: true)));
    } catch (error) {
      Get.snackbar(
        'Thông báo',
        'Không thể đánh dấu tất cả là đã đọc.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> deleteNotification(String notificationId) async {
    try {
      await _repository.deleteNotification(notificationId);

      notifications.removeWhere((item) => item.id == notificationId);
    } catch (error) {
      Get.snackbar('Thông báo', 'Không thể xóa thông báo.', snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  void onClose() {
    _notificationSubscription?.cancel();
    _unreadSubscription?.cancel();
    super.onClose();
  }
}
