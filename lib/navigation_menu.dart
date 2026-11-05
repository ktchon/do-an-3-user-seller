import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/features/personalization/screens/settings/settings.dart';
import 'package:shop_app/features/shop/controllers/notification/notification_controller.dart';
import 'package:shop_app/features/shop/screens/home/home.dart';
import 'package:shop_app/features/shop/screens/notification/notification_screen.dart';
import 'package:shop_app/features/shop/screens/store/store.dart';
import 'package:shop_app/features/shop/screens/wishlist/wishlist.dart';

class NavigationMenu extends StatelessWidget {
  const NavigationMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(NavigationController());
    // Đăng ký sớm để Firestore stream bắt đầu ngay khi vào app
    Get.put(NotificationController());

    // Định nghĩa màu chủ đạo khi được chọn (ví dụ màu xanh lá)
    final Color selectedColor = Colors.green;
    final Color unselectedColor = Colors.grey.shade600;

    return Scaffold(
      bottomNavigationBar: Obx(() {
        // ⚠️ QUAN TRỌNG: đọc unreadCount BÊN TRONG Obx
        // để NavigationBar rebuild khi count thay đổi
        final unread = Get.find<NotificationController>().unreadCount.value;
        final selectedIndex = controller.selectedIndex.value;

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: Color(0xFFE0E0E0), width: 1.0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              // Loại bỏ hiệu ứng container màu nhạt khi chọn
              indicatorColor: Colors.transparent,

              
              iconTheme: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return IconThemeData(color: selectedColor);
                }
                return IconThemeData(color: unselectedColor);
              }),

              // Đồng bộ màu và style cho Label (chữ) theo trạng thái
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return TextStyle(color: selectedColor, fontWeight: FontWeight.w600, fontSize: 12);
                }
                return TextStyle(
                  color: unselectedColor,
                  fontWeight: FontWeight.normal,
                  fontSize: 12,
                );
              }),
            ),
            child: NavigationBar(
              backgroundColor: Colors.white,
              height: 70,
              elevation: 0,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) => controller.selectedIndex.value = index,
              destinations: [
                const NavigationDestination(icon: Icon(Iconsax.home_copy), label: 'Trang chủ'),
                const NavigationDestination(icon: Icon(Iconsax.shop_copy), label: 'Cửa hàng'),
                const NavigationDestination(icon: Icon(Iconsax.heart_copy), label: 'Yêu thích'),
                NavigationDestination(
                  icon: _BadgeIcon(icon: Iconsax.notification_copy, count: unread),
                  label: 'Thông báo',
                ),
                const NavigationDestination(icon: Icon(Iconsax.user_copy), label: 'Hồ sơ'),
              ],
            ),
          ),
        );
      }),
      body: Obx(() => controller.screens[controller.selectedIndex.value]),
    );
  }
}

/// Widget badge đỏ — nhận count từ ngoài, không cần Obx bên trong
class _BadgeIcon extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final int count;

  const _BadgeIcon({required this.icon, required this.count, this.color});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, color: color),
        if (count > 0)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}

class NavigationController extends GetxController {
  final Rx<int> selectedIndex = 0.obs;
  final screens = [
    HomeScreen(),
    StoreScreen(),
    FavouriteScrenn(),
    NotificationScreen(),
    SettingScreen(),
  ];
}
