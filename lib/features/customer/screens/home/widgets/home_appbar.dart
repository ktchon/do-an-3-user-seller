import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/common/widgets/custom_shapes/containers/search_container.dart';
import 'package:shop_app/common/widgets/icons/cart_counter_icon.dart';
import 'package:shop_app/common/widgets/icons/chat_inbox_icon_button.dart';
import 'package:shop_app/common/widgets/icons/order_icon.dart';
import 'package:shop_app/features/customer/controllers/home_controller.dart';
import 'package:shop_app/features/customer/screens/cart/cart.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/features/customer/screens/search/search_page.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/device/device_utility.dart';

class HomeAppbar extends StatefulWidget implements PreferredSizeWidget {
  const HomeAppbar({super.key});

  @override
  State<HomeAppbar> createState() => _HomeAppbarState();

  @override
  Size get preferredSize => Size.fromHeight(TDeviceUtils.getAppBarHeight());
}

class _HomeAppbarState extends State<HomeAppbar> {
  late final HomeController searchController;

  @override
  void initState() {
    super.initState();
    searchController = Get.put(HomeController());
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: TColors.primary,
      automaticallyImplyLeading: false,
      leadingWidth: 46, // Giảm từ mặc định 56 để leading không bị thừa khoảng trống
      titleSpacing: 2, // Khoảng cách gọn giữa leading và title
      leading: const Align(
        alignment: Alignment.center,
        child: ChatInboxIconButton(
          iconSize: 32, // Cân hơn với chiều cao AppBar và các icon bên phải
          color: Colors.white,
          autoWatchInbox: true,
        ),
      ),
      title: GestureDetector(
        onTap: () => Get.to(() => const SearchPage()),
        child: Obx(
          () => SearchContainer(
            key: ValueKey(searchController.hintText.value),
            text: searchController.hintText.value,
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              OrderCounterIcon(onPressed: () => Get.to(() => const OrderScreen())),
              const SizedBox(width: 2),
              Padding(
                padding: EdgeInsets.only(bottom: 6),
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
}
