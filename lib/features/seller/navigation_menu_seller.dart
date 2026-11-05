import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/repositories/seller_product_repository.dart';
import 'package:shop_app/features/seller/screens/dashboard/seller_dashboard_screen.dart';
import 'package:shop_app/features/seller/screens/products/seller_products_screen.dart';
import 'package:shop_app/features/seller/screens/products/seller_product_form_screen.dart';
import 'package:shop_app/features/seller/screens/shop_profile/seller_shop_profile_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class NavigationMenuSeller extends StatefulWidget {
  const NavigationMenuSeller({super.key});

  @override
  State<NavigationMenuSeller> createState() => _NavigationMenuSellerState();
}

class _NavigationMenuSellerState extends State<NavigationMenuSeller> {
  static const Color _primary = TColors.primarySeller;

  late final SellerNavigationController controller;

  double _right = 16;
  double _bottom = 20;

  @override
  void initState() {
    super.initState();

    controller = Get.isRegistered<SellerNavigationController>()
        ? Get.find<SellerNavigationController>()
        : Get.put(SellerNavigationController());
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
              _buildDestination(icon: Iconsax.box_copy, label: 'Sản phẩm'),
              _buildDestination(icon: Iconsax.receipt_2_copy, label: 'Đơn hàng'),
              _buildDestination(icon: Iconsax.message_copy, label: 'Tin nhắn'),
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
                      () => Container(color: Colors.green),
                      // TODO: thay bằng SellerAiBusinessScreen().
                    );
                  },
                  child: Material(
                    color: _primary,
                    elevation: 5,
                    shadowColor: Colors.black.withValues(alpha: 0.20),
                    shape: const CircleBorder(),
                    child: const SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(Iconsax.magic_star, color: Colors.white, size: 27),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  NavigationDestination _buildDestination({required IconData icon, required String label}) {
    return NavigationDestination(icon: Icon(icon), selectedIcon: Icon(icon), label: label);
  }
}

class SellerNavigationController extends GetxController {
  final RxInt selectedIndex = 0.obs;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  late final SellerProductRepository _productRepository = SellerProductRepository(
    firestore: _firestore,
    auth: _auth,
  );

  late final Future<String> _shopIdFuture = _loadShopId();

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
          onOpenProduct: (product) {
            Get.snackbar(
              'Chi tiết sản phẩm',
              'Màn hình xem và chỉnh sửa sản phẩm sẽ được bổ sung tiếp.',
              snackPosition: SnackPosition.BOTTOM,
            );
          },
        );
      },
    ),
    const Center(child: Text('Quản lý đơn hàng')),
    const Center(child: Text('Tin nhắn')),
    SellerShopProfileScreen(),
  ];
}
