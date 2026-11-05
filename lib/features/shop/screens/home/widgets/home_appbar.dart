import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/search_container.dart';
import 'package:shop_app/common/widgets/icons/cart_counter_icon.dart';
import 'package:shop_app/common/widgets/icons/order_icon.dart';
import 'package:shop_app/features/shop/controllers/home_controller.dart';
import 'package:shop_app/features/shop/screens/cart/cart.dart';
import 'package:shop_app/features/shop/screens/order/order.dart';
import 'package:shop_app/features/shop/screens/search/search_page.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/sizes.dart';
import 'package:shop_app/utils/device/device_utility.dart';

class HomeAppbar extends StatelessWidget implements PreferredSizeWidget {
  const HomeAppbar({super.key});

  @override
  Widget build(BuildContext context) {
    final searchController = Get.put(HomeController());

    return AppBar(
      backgroundColor: TColors.primary,
      automaticallyImplyLeading: false,
      titleSpacing: 8,
      title: GestureDetector(
        onTap: () => Get.to(() => const SearchPage()),
        child: SearchContainer(
          key: ValueKey(searchController.hintText.value),
          text: searchController.hintText.value,
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: OrderCounterIcon(onPressed: () => Get.to(() => const OrderScreen())),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: CartCounterIcon(
                  colorCart: true,
                  onPressed: () => Get.to(() => const CartItemScreen()),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(TDeviceUtils.getAppBarHeight());
}
