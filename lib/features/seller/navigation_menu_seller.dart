import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/seller/models/seller_product_model.dart';

import 'package:shop_app/features/seller/repositories/seller_product_repository.dart';
import 'package:shop_app/features/seller/screens/ai_business/seller_ai_business_screen.dart';
import 'package:shop_app/features/seller/screens/chat/seller_chat_inbox_screen.dart';
import 'package:shop_app/features/seller/screens/dashboard/seller_dashboard_screen.dart';
import 'package:shop_app/features/seller/screens/order/seller_orders_screen.dart';
import 'package:shop_app/features/seller/screens/products/seller_products_screen.dart';
import 'package:shop_app/features/seller/screens/products/seller_product_form_screen.dart';
import 'package:shop_app/features/seller/screens/shop_profile/seller_shop_profile_screen.dart';
import 'package:shop_app/features/seller/services/seller_presence_service.dart';
import 'package:shop_app/utils/constants/colors.dart';

class NavigationMenuSeller extends StatefulWidget {
  const NavigationMenuSeller({super.key});

  @override
  State<NavigationMenuSeller> createState() => _NavigationMenuSellerState();
}

class _NavigationMenuSellerState extends State<NavigationMenuSeller> {
  static const Color _primary = TColors.primarySeller;

  late final SellerNavigationController controller;
  late final ChatController chatController;

  double _right = 16;
  double _bottom = 20;

  @override
  void initState() {
    super.initState();

    controller = Get.isRegistered<SellerNavigationController>()
        ? Get.find<SellerNavigationController>()
        : Get.put(SellerNavigationController());

    chatController = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put(ChatController());

    SellerPresenceService.instance.start();

    // Theo dõi inbox độc lập với Customer inbox.
    chatController.watchSellerInbox();
  }

  @override
  void dispose() {
    SellerPresenceService.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: Obx(() {
        final selectedIndex = controller.selectedIndex.value;

        return NavigationBarTheme(
          data: NavigationBarThemeData(
            indicatorColor: Colors.transparent,
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const IconThemeData(color: _primary);
              }

              return IconThemeData(color: Colors.grey.shade600);
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(color: _primary, fontWeight: FontWeight.w600, fontSize: 12);
              }

              return TextStyle(
                color: Colors.grey.shade600,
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
            onDestinationSelected: (index) {
              controller.selectedIndex.value = index;
            },
            destinations: [
              _buildDestination(icon: Iconsax.category_copy, label: 'Tổng quan'),
              _buildDestination(
                icon: Iconsax.box_copy,
                label: 'Sản phẩm',
                notificationBadgeCount: controller.unreadProductNotificationCount,
              ),
              _buildDestination(
                icon: Iconsax.receipt_2_copy,
                label: 'Đơn hàng',
                notificationBadgeCount: controller.unreadOrderNotificationCount,
              ),
              _buildDestination(
                icon: Iconsax.message_copy,
                label: 'Tin nhắn',
                showMessageBadge: true,
              ),
              _buildDestination(icon: Iconsax.shop_copy, label: 'Hồ sơ'),
            ],
          ),
        );
      }),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxRight = (constraints.maxWidth - 64).clamp(8.0, double.infinity).toDouble();

          final maxBottom = (constraints.maxHeight - 64).clamp(8.0, double.infinity).toDouble();

          return Stack(
            fit: StackFit.expand,
            children: [
              Obx(() => controller.screens[controller.selectedIndex.value]),

              Positioned(
                right: _right.clamp(8.0, maxRight).toDouble(),
                bottom: _bottom.clamp(8.0, maxBottom).toDouble(),
                child: GestureDetector(
                  onPanUpdate: (details) {
                    setState(() {
                      _right = (_right - details.delta.dx).clamp(8.0, maxRight).toDouble();

                      _bottom = (_bottom - details.delta.dy).clamp(8.0, maxBottom).toDouble();
                    });
                  },

                  onTap: () {
                    Get.to(
                      () => const SellerAiBusinessScreen(),
                      transition: Transition.rightToLeft,
                      duration: const Duration(milliseconds: 250),
                    );
                  },

                  child: Image.asset(
                    'assets/logo/ai_assistant.png',
                    width: 68,
                    height: 68,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  NavigationDestination _buildDestination({
    required IconData icon,
    required String label,
    bool showMessageBadge = false,
    RxInt? notificationBadgeCount,
  }) {
    Widget buildIcon() {
      if (showMessageBadge) {
        return _buildMessageDestinationIcon(icon);
      }

      if (notificationBadgeCount != null) {
        return _buildNotificationDestinationIcon(icon, notificationBadgeCount);
      }

      return Icon(icon);
    }

    return NavigationDestination(icon: buildIcon(), selectedIcon: buildIcon(), label: label);
  }

  Widget _buildMessageDestinationIcon(IconData icon) {
    return Obx(() {
      final unreadCount = chatController.totalSellerUnreadCount;

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon),

          if (unreadCount > 0)
            Positioned(
              top: -5,
              right: -8,
              child: Container(
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }

  Widget _buildNotificationDestinationIcon(IconData icon, RxInt unreadCount) {
    return Obx(() {
      return _buildBadgeIcon(icon, unreadCount.value);
    });
  }

  Widget _buildBadgeIcon(IconData icon, int unreadCount) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),

        if (unreadCount > 0)
          Positioned(
            top: -5,
            right: -8,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class SellerNavigationController extends GetxController {
  final RxInt selectedIndex = 0.obs;

  final RxInt unreadOrderNotificationCount = 0.obs;
  final RxInt unreadProductNotificationCount = 0.obs;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _notificationSubscription;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late final SellerProductRepository _productRepository = SellerProductRepository(
    firestore: _firestore,
    auth: _auth,
  );

  late final Future<String> _shopIdFuture = _loadShopId();

  @override
  void onInit() {
    super.onInit();
    _watchSellerNotificationCounts();
  }

  void _watchSellerNotificationCounts() {
    final user = _auth.currentUser;

    if (user == null) {
      debugPrint('[SellerNotification] Seller chưa đăng nhập.');
      return;
    }

    _notificationSubscription = _firestore
        .collection('Notifications')
        .where('userId', isEqualTo: user.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen(
          (snapshot) {
            var orderCount = 0;
            var productCount = 0;

            for (final doc in snapshot.docs) {
              final data = doc.data();
              final type = data['type']?.toString();

              if (type == 'order') {
                orderCount++;
              } else if (type == 'product') {
                productCount++;
              }
            }

            unreadOrderNotificationCount.value = orderCount;
            unreadProductNotificationCount.value = productCount;

            debugPrint(
              '[SellerNotification] '
              'Unread orders: $orderCount, '
              'unread products: $productCount',
            );
          },
          onError: (error) {
            debugPrint('[SellerNotification] Watch notification error: $error');
          },
        );
  }

  @override
  void onClose() {
    _notificationSubscription?.cancel();
    super.onClose();
  }

  Future<String> _loadShopId() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Chưa đăng nhập Firebase Authentication.');
    }

    try {
      final snapshot = await _firestore
          .collection('Shops')
          .where('ownerId', isEqualTo: user.uid)
          .limit(1)
          .get();

      debugPrint('[Seller] Current UID: ${user.uid}');
      debugPrint('[Seller] Shops documents: ${snapshot.docs.length}');

      if (snapshot.docs.isEmpty) {
        throw StateError(
          'Không tìm thấy cửa hàng cho UID ${user.uid}. '
          'Hãy kiểm tra collection Shops, trường ownerId '
          'và Firebase project đang được ứng dụng sử dụng.',
        );
      }

      final shopDoc = snapshot.docs.first;
      final shopData = shopDoc.data();

      if (shopData['status'] != 'ACTIVE') {
        throw StateError(
          'Cửa hàng hiện không hoạt động '
          '(status: ${shopData['status']}).',
        );
      }

      // Dùng ID document của Shops, không dùng UID của User.
      return shopDoc.id;
    } catch (error, stackTrace) {
      debugPrint('[Seller] Load shop error: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<void> _openAddProduct() async {
    try {
      final shopId = await _shopIdFuture;

      final result = await Get.to<bool>(
        () => SellerProductFormScreen(shopId: shopId, repository: _productRepository),
      );

      // SellerProductsScreen lắng nghe Firestore stream,
      // nên không cần thêm sản phẩm thủ công vào danh sách.
      if (result == true) {
        selectedIndex.refresh();
      }
    } catch (error) {
      Get.snackbar(
        'Không thể mở form sản phẩm',
        error.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _openEditProduct(SellerProductModel product) async {
    try {
      final shopId = await _shopIdFuture;

      if (product.shopId != shopId) {
        throw StateError('Sản phẩm không thuộc cửa hàng hiện tại.');
      }

      final result = await Get.to<bool>(
        () => SellerProductFormScreen(
          shopId: shopId,
          repository: _productRepository,
          product: product,
        ),
      );

      if (result == true) {
        selectedIndex.refresh();
      }
    } catch (error) {
      Get.snackbar(
        'Không thể mở chỉnh sửa sản phẩm',
        error.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  late final List<Widget> screens = [
    const SellerDashboardScreen(),
    FutureBuilder<String>(
      future: _shopIdFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 42),
                  const SizedBox(height: 12),
                  const Text('Không thể tải thông tin cửa hàng.', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      Get.snackbar(
                        'Thông tin cửa hàng',
                        snapshot.error?.toString() ??
                            'Vui lòng kiểm tra dữ liệu Shop trên Firestore.',
                        snackPosition: SnackPosition.BOTTOM,
                      );
                    },
                    child: const Text('Xem chi tiết lỗi'),
                  ),
                ],
              ),
            ),
          );
        }

        return SellerProductsScreen(
          shopId: snapshot.data!,
          onAddProduct: _openAddProduct,
          onOpenProduct: _openEditProduct,
        );
      },
    ),
    FutureBuilder<String>(
      future: _shopIdFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.error?.toString() ?? 'Không thể tải thông tin cửa hàng.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return SellerOrdersScreen(shopId: snapshot.data!);
      },
    ),
    const SellerChatInboxScreen(),
    SellerShopProfileScreen(),
  ];
}
