import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/widgets/loaders/animation_loader.dart';
import 'package:shop_app/features/customer/controllers/coupon/coupon_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/screens/cart/widgets/cart_items.dart';
import 'package:shop_app/features/customer/screens/checkout/checkout.dart';
import 'package:shop_app/navigation_menu.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/formatters/formatter.dart';

class CartItemScreen extends StatelessWidget {
  const CartItemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cartController = CartController.instance;
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          iconTheme: IconThemeData(
            color: Colors.white, // màu icon back
          ),
          title: Text(
            'Giỏ hàng',
            style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
          ),
          backgroundColor: TColors.primary,
        ),
        body: Obx(() {
          // Widget hiển thị khi không tìm thấy sản phẩm (giỏ hàng trống)
          final emptyWidget = CAnimationLoaderWidget(
            text: 'Giỏ hàng đang TRỐNG.',
            animation: 'assets/logo/shopping-cart.json',
            showAction: true,
            actionText: 'Đi mua sắm ngay nào!',
            onActionPressed: () => Get.off(() => const NavigationMenu()),
          );

          if (cartController.cartItems.isEmpty) {
            return emptyWidget;
          } else {
            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Obx(
                      () => Row(
                        children: [
                          Checkbox(
                            value: cartController.isAllCartItemsSelected,
                            onChanged: (value) {
                              if (value == null) return;

                              cartController.toggleSelectAllCartItems(value);
                            },
                          ),
                          const Text('Chọn tất cả', style: TextStyle(fontWeight: FontWeight.w500)),
                          const Spacer(),
                          Text(
                            '${cartController.selectedCartItems.length}/${cartController.cartItems.length} sản phẩm',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    CartItems(),
                  ],
                ),
              ),
            );
          }
        }),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.all(20),
          child: cartController.cartItems.isEmpty
              ? null
              : Obx(() {
                  final hasSelectedItems = cartController.hasSelectedCartItems;

                  final formattedTotal = TFormatter.formatVND(cartController.selectedTotalPrice);

                  return ElevatedButton(
                    onPressed: !hasSelectedItems
                        ? null
                        : () {
                            cartController.isBuyNow.value = false;

                            CouponController.instance.appliedCoupon.value = null;
                            CouponController.instance.discount.value = 0;

                            Get.to(() => CheckoutScreen());
                          },
                    child: Text(
                      hasSelectedItems ? 'Thanh Toán $formattedTotal' : 'Vui lòng chọn sản phẩm',
                    ),
                  );
                }),
        ),
      ),
    );
  }
}
