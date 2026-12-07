import 'package:flutter/material.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';

import 'package:shop_app/common/widgets/products/cart/add_remove_button.dart';
import 'package:shop_app/common/widgets/products/cart/cart_item.dart';
import 'package:shop_app/common/widgets/text/product_price_text.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';

class CartItems extends StatelessWidget {
  const CartItems({super.key, this.showAddRemoveButton = true, this.items});

  final bool showAddRemoveButton;
  final List<CartItemModel>? items;

  @override
  Widget build(BuildContext context) {
    final cartController = CartController.instance;

    Widget buildCartList(List<CartItemModel> cartItems) {
      if (cartItems.isEmpty) {
        return const SizedBox.shrink();
      }

      // Chỉ hiển thị checkbox trong danh sách giỏ hàng chính.
      final showCheckbox = showAddRemoveButton && items == null;

      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemCount: cartItems.length,
        itemBuilder: (_, index) {
          final item = cartItems[index];

          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (showCheckbox)
                    SizedBox(
                      width: 40,
                      child: Obx(
                        () => Checkbox(
                          value: cartController.selectedCartItemKeys.contains(
                            cartController.getCartItemKey(item),
                          ),
                          onChanged: (value) {
                            if (value == null) return;

                            cartController.toggleCartItemSelection(item, value);
                          },
                        ),
                      ),
                    ),
                  Expanded(child: CartItem(cartItem: item)),
                ],
              ),

              if (showAddRemoveButton)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        SizedBox(width: showCheckbox ? 40 : 66),
                        ProductQuantityWithAddRemoveButton(
                          quantity: item.quantity,
                          remove: () => cartController.removeOneFromCart(item),
                          add: () => cartController.addOneToCart(item),
                        ),
                      ],
                    ),
                    ProductPriceText(price: item.price * item.quantity, isLarge: false),
                  ],
                ),

              const Divider(),
            ],
          );
        },
      );
    }

    // Checkout truyền danh sách riêng, không cần Obx bên ngoài.
    if (items != null) {
      return buildCartList(items!);
    }

    // Giỏ hàng chính theo dõi cartItems.
    return Obx(() => buildCartList(cartController.cartItems));
  }
}
