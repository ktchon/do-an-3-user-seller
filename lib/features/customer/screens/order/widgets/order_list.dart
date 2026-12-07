import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/rounded_container.dart';
import 'package:shop_app/common/widgets/loaders/animation_loader.dart';
import 'package:shop_app/features/customer/controllers/order_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/controllers/reviews/review_controller.dart';
import 'package:shop_app/features/customer/screens/cart/cart.dart';
import 'package:shop_app/features/customer/screens/order/order_detail.dart';
import 'package:shop_app/features/customer/screens/product_reviews/user_review_detail_screen.dart';
import 'package:shop_app/features/customer/screens/product_reviews/write_review.dart';
import 'package:shop_app/navigation_menu.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/formatters/formatter.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/formatters/order_status_formatter.dart';

class OrderListItem extends StatelessWidget {
  const OrderListItem({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(OrderController());
    final cartController = CartController.instance;

    final emptyWidget = CAnimationLoaderWidget(
      text: 'Chưa có đơn đặt hàng nào!',
      animation: 'assets/logo/shopping-cart.json',
      showAction: true,
      actionText: 'Mua sắm ngay thôi!',
      onActionPressed: () => Get.off(() => const NavigationMenu()),
    );

    return Obx(() {
      if (controller.isLoadingOrders.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.hasOrderError.value) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Không thể tải danh sách đơn hàng.'),
              const SizedBox(height: 8),
              TextButton(onPressed: controller.fetchUserOrders, child: const Text('Thử lại')),
            ],
          ),
        );
      }

      final orders = controller.userOrders.where((order) => order.items.isNotEmpty).toList();

      if (orders.isEmpty) {
        return emptyWidget;
      }

      return ListView.separated(
        itemCount: orders.length,
        shrinkWrap: true,
        separatorBuilder: (_, __) => SizedBox(height: 12),
        itemBuilder: (_, index) {
          final order = orders[index];

          final firstItem = order.items.first;

          final totalQuantity = order.items.fold<int>(0, (total, item) => total + item.quantity);

          final statusColor = OrderStatusFormatter.statusColor(order);
          final statusText = OrderStatusFormatter.displayStatus(order);

          final reviewController = ReviewController.instance;

          if (OrderStatusFormatter.isDelivered(order)) {
            reviewController.checkUserReviewed(firstItem.productId);
          }

          if (OrderStatusFormatter.isDelivered(order)) {
            reviewController.checkUserReviewed(firstItem.productId);
          }

          return RoundedContainer(
            showBorder: true,
            padding: const EdgeInsets.all(12),
            borderColor: TColors.grey,
            child: Column(
              children: [
                /// PRODUCT ROW
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    /// IMAGE
                    Container(
                      width: 90,
                      height: 110,
                      decoration: BoxDecoration(
                        color: const Color.fromARGB(255, 236, 235, 235),
                        borderRadius: BorderRadius.circular(8),
                        image: DecorationImage(
                          image: NetworkImage(firstItem.image ?? ''),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    /// INFO
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// NAME
                          Text(
                            firstItem.title ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),

                          /// STATUS
                          Row(
                            children: [
                              Text("Trạng thái:", style: Theme.of(context).textTheme.labelLarge),
                              SizedBox(width: 2),
                              Text(
                                statusText,
                                style: Theme.of(
                                  context,
                                ).textTheme.labelLarge!.apply(color: statusColor),
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          Text(
                            "Số lượng: $totalQuantity sản phẩm",
                            style: Theme.of(context).textTheme.labelMedium,
                          ),

                          const SizedBox(height: 6),

                          /// DELIVERY DATE
                          Text(
                            "Ngày giao: ${order.formattedDeliveryDate}",
                            style: Theme.of(context).textTheme.labelMedium,
                          ),

                          const SizedBox(height: 4),

                          Row(
                            children: [
                              Text("Tổng tiền: ", style: Theme.of(context).textTheme.labelLarge),
                              Text(
                                TFormatter.formatVND(order.totalAmount),
                                style: Theme.of(
                                  context,
                                ).textTheme.labelLarge!.apply(color: Colors.green),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    IconButton(
                      onPressed: () => Get.to(OrderDetailScreen(order: order)),
                      icon: const Icon(Iconsax.arrow_right_3_copy),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (order.status == OrderStatus.delivered)
                      Obx(() {
                        final controller = ReviewController.instance;
                        final isReviewed = controller.reviewedMap[firstItem.productId] ?? false;

                        return SizedBox(
                          width: 120,
                          height: 40,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              side: BorderSide(color: Colors.white),
                              backgroundColor: isReviewed ? Colors.green : Colors.redAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            onPressed: () {
                              if (isReviewed) {
                                /// Xem lại đánh giá
                                Get.to(
                                  () => UserReviewDetailScreen(
                                    productId: firstItem.productId,
                                    item: firstItem,
                                  ),
                                );
                              } else {
                                /// Viết đánh giá
                                controller.resetForm();
                                Get.to(() => WriteReviewScreen(item: firstItem));
                              }
                            },
                            child: Text(
                              isReviewed ? "Xem đánh giá" : "Viết đánh giá",
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        );
                      }),
                    SizedBox(width: 10),
                    if (OrderStatusFormatter.canReorder(order))
                      SizedBox(
                        width: 80,
                        height: 40,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            side: BorderSide(color: Colors.white),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () {
                            cartController.addOrderItemsToCart(order.items);
                            Get.to(() => const CartItemScreen());
                          },
                          child: const Text("Mua lại", style: TextStyle(fontSize: 12)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    });
  }
}
