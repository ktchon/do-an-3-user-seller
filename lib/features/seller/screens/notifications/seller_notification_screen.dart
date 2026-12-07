import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/features/seller/controllers/seller_notification_controller.dart';

import 'package:shop_app/features/seller/screens/notifications/widgets/seller_notification_widgets.dart';
import 'package:shop_app/features/seller/screens/shop_follow/seller_follower_detail_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerNotificationScreen extends StatefulWidget {
  const SellerNotificationScreen({super.key});

  @override
  State<SellerNotificationScreen> createState() => _SellerNotificationScreenState();
}

class _SellerNotificationScreenState extends State<SellerNotificationScreen> {
  late final SellerNotificationController controller;

  @override
  void initState() {
    super.initState();

    controller = Get.isRegistered<SellerNotificationController>()
        ? Get.find<SellerNotificationController>()
        : Get.put(SellerNotificationController(), permanent: true);
  }

  Future<void> _openNotification(dynamic notification) async {
    if (!notification.isRead) {
      await controller.markAsRead(notification.id);
    }

    final subtype = notification.subtype?.toString() ?? '';

    if (subtype == 'new_follower') {
      final customerId = (notification.data?['customerId'] ?? '').toString().trim();

      if (customerId.isEmpty) {
        Get.snackbar(
          'Thông báo',
          'Không tìm thấy thông tin khách hàng.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      Get.to(() => SellerFollowerDetailScreen(customerId: customerId));
    }

    // Đơn hàng và kết quả duyệt sản phẩm chỉ hiển thị.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: const Text(
          'Thông báo',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: TColors.primarySeller,
        foregroundColor: Colors.white,
        iconTheme: IconThemeData(color: Colors.white),
        actions: [
          Obx(
            () => controller.unreadCount.value > 0
                ? TextButton(
                    onPressed: controller.markAllAsRead,
                    child: const Text('Đọc tất cả', style: TextStyle(color: Colors.white)),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator(color: TColors.primarySeller));
        }

        if (controller.errorMessage.value.isNotEmpty && controller.notifications.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(controller.errorMessage.value, textAlign: TextAlign.center),
            ),
          );
        }

        if (controller.notifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Iconsax.notification, size: 56, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                const Text(
                  'Chưa có thông báo nào',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Các thông báo về cửa hàng sẽ xuất hiện tại đây.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          itemCount: controller.notifications.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 1, indent: 74, color: Color(0xFFE5E7EB)),
          itemBuilder: (context, index) {
            final notification = controller.notifications[index];

            return SellerNotificationTile(
              notification: notification,
              onTap: () => _openNotification(notification),
              onDelete: () {
                controller.deleteNotification(notification.id);
              },
            );
          },
        );
      }),
    );
  }
}
