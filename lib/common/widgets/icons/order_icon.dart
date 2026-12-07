import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:shop_app/features/customer/controllers/order_controller.dart';

class OrderCounterIcon extends StatelessWidget {
  const OrderCounterIcon({super.key, this.onPressed});
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) {
    // final dark = THelperFunctions.isDarkMode(context);
    final controller = Get.put(OrderController());
    return Obx(
      () => Stack(
        children: [
          IconButton(
            padding: EdgeInsets.all(0),
            onPressed: onPressed,
            icon: Image.asset(
              'assets/logo/order-logo.png',
              width: 22,
              height: 22,
              color: Colors.white,
            ),
          ),
          if (controller.noOfOrderItems.value > 0)
            Positioned(
              right: 10,
              top: 9,
              child: Container(
                height: 8,
                width: 8,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Center(
                  child: Text(
                    '.',
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge!.apply(color: Colors.white, fontSizeFactor: 0.8),
                  ),
                ),
              ),
            ),
          SizedBox(),
        ],
      ),
    );
  }
}
