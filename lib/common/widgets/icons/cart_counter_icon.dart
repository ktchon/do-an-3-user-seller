import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';

class CartCounterIcon extends StatelessWidget {
  const CartCounterIcon({super.key, this.onPressed, this.colorCart = false});
  final void Function()? onPressed;
  final bool colorCart;

  @override
  Widget build(BuildContext context) {
    // final dark = THelperFunctions.isDarkMode(context);
    final controller = Get.put(CartController());
    return Stack(
      children: [
        IconButton(
          padding: EdgeInsets.all(0),
          onPressed: onPressed,
          icon: Image.asset(
            'assets/logo/icon-cart.png',
            width: 26,
            height: 26,
            color: colorCart ? Colors.white : Colors.green,
          ),
        ),
        Positioned(
          right: 3,
          top: 7,
          child: Container(
            height: 16,
            width: 16,
            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(100)),
            child: Center(
              child: Obx(
                () => Text(
                  controller.noOfCartItems.toString(),
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge!.apply(color: Colors.white, fontSizeFactor: 0.8),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
