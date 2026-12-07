import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/notification/notification_repository.dart';
import 'package:shop_app/data/orders/order_repository.dart';
import 'package:shop_app/features/customer/models/notification/notification_model.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/features/customer/screens/order/order_detail.dart';
import 'package:shop_app/features/customer/screens/product_reviews/product_reviews_rating.dart';
import 'package:shop_app/navigation_menu.dart';

class NotificationController extends GetxController {
  static NotificationController get instance => Get.find();

  final NotificationRepository _repo = NotificationRepository();

  // ── OBSERVABLES ──────────────────────────────────────────────
  final RxList<AppNotification> _allNotifications = <AppNotification>[].obs;
  final RxInt unreadCount = 0.obs;
  final RxBool isLoading = true.obs;
  final RxString selectedTab = 'all'.obs;
  final RxBool isDeleting = false.obs;
  final RxSet<String> selectedIds = <String>{}.obs;
  final RxBool isSelectMode = false.obs;

  StreamSubscription? _notificationStream;
  StreamSubscription? _unreadStream;

  final OrderRepository _orderRepository = OrderRepository();

  // ── GETTERS ──────────────────────────────────────────────────
  List<AppNotification> get filteredNotifications {
    if (selectedTab.value == 'all') return _allNotifications;
    return _allNotifications.where((n) => n.type.value == selectedTab.value).toList();
  }

  bool get hasUnread => unreadCount.value > 0;

  // ── LIFECYCLE ────────────────────────────────────────────────
  @override
  void onInit() {
    super.onInit();
    _startListening();
  }

  @override
  void onClose() {
    _notificationStream?.cancel();
    _unreadStream?.cancel();
    super.onClose();
  }

  // ── STREAM ───────────────────────────────────────────────────
  void _startListening() {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      isLoading.value = false;
      return;
    }

    // Stream notifications
    _notificationStream = _repo
        .watchUserNotifications(userId)
        .listen(
          (list) {
            final visibleNotifications = list
                .where((notification) => notification.type != NotificationType.chat)
                .toList();

            _allNotifications.assignAll(visibleNotifications);

            // Badge chỉ đếm các thông báo không phải chat.
            unreadCount.value = visibleNotifications
                .where((notification) => !notification.isRead)
                .length;

            isLoading.value = false;
          },
          onError: (e) {
            print('[NotificationController] Error: $e');
            isLoading.value = false;
          },
        );
  }

  // ── ACTIONS ──────────────────────────────────────────────────
  void changeTab(String tab) {
    selectedTab.value = tab;
    exitSelectMode();
  }

  Future<void> markAsRead(String id) async {
    await _repo.markAsRead(id);
  }

  Future<void> markAllAsRead() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    await _repo.markAllAsRead(userId);
    Get.snackbar('✅', 'Đã đánh dấu tất cả là đã đọc', snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> deleteNotification(String id) async {
    await _repo.deleteNotification(id);
  }

  Future<void> deleteAll() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    isDeleting.value = true;
    await _repo.deleteAllForUser(userId);
    isDeleting.value = false;
    Get.snackbar('🗑️', 'Đã xóa tất cả thông báo', snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> deleteSelected() async {
    if (selectedIds.isEmpty) return;
    isDeleting.value = true;
    for (final id in List<String>.from(selectedIds)) {
      await _repo.deleteNotification(id);
    }
    isDeleting.value = false;
    exitSelectMode();
  }

  // ── SELECT MODE ───────────────────────────────────────────────
  void enterSelectMode() => isSelectMode.value = true;
  void exitSelectMode() {
    isSelectMode.value = false;
    selectedIds.clear();
  }

  void toggleSelect(String id) {
    if (selectedIds.contains(id)) {
      selectedIds.remove(id);
    } else {
      selectedIds.add(id);
    }
  }

  void selectAll() {
    selectedIds.addAll(filteredNotifications.map((n) => n.id));
  }

  // ── NAVIGATION KHI TAP ─────────────

  Future<void> handleNotificationTap(AppNotification noti) async {
    if (!noti.isRead) {
      markAsRead(noti.id);
    }

    switch (noti.type) {
      case NotificationType.order:
        final data = noti.data;
        final orderId = data?['orderId']?.toString().trim() ?? '';
        final collection = data?['orderCollection']?.toString();

        if (orderId.isEmpty) {
          Get.to(() => const OrderScreen());
          return;
        }

        try {
          final order = await _orderRepository.fetchOrderById(orderId, collection: collection);

          Get.to(() => OrderDetailScreen(order: order));
        } catch (e) {
          Get.snackbar(
            'Không thể mở đơn hàng',
            'Đơn hàng không tồn tại hoặc bạn không có quyền truy cập.',
            snackPosition: SnackPosition.BOTTOM,
          );

          // Fallback để người dùng vẫn xem được danh sách.
          Get.to(() => const OrderScreen());
        }
        break;

      case NotificationType.promo:
      case NotificationType.personal:
      case NotificationType.chat:
      case NotificationType.system:
        Get.offAll(() => NavigationMenu());
        break;

      case NotificationType.review:
        final data = noti.data ?? {};

        // Thông báo Shop phản hồi đánh giá.
        if (noti.subtype == 'seller_reply') {
          final productId = (data['productId'] ?? '').toString().trim();
          final reviewId = (data['reviewId'] ?? '').toString().trim();

          if (productId.isNotEmpty && reviewId.isNotEmpty) {
            Get.to(() => ProductReviewsRating(productId: productId, reviewId: reviewId));
            return;
          }

          Get.snackbar(
            'Không thể mở đánh giá',
            'Thông tin sản phẩm hoặc đánh giá không hợp lệ.',
            snackPosition: SnackPosition.BOTTOM,
          );

          Get.offAll(() => NavigationMenu());
          return;
        }

        // Giữ hành vi cũ cho các loại review notification khác.
        Get.to(() => const OrderScreen());
        break;
    }
  }

  // ── HELPER ───────────────────────────────────────────────────
  String getTimeAgo(DateTime createdAt) {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inSeconds < 60) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }
}
