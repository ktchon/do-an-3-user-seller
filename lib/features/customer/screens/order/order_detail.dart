import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/common/widgets/custom_shapes/containers/rounded_container.dart';
import 'package:shop_app/features/customer/controllers/order_controller.dart';
import 'package:shop_app/features/customer/controllers/order_tracking_controller.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/models/order_model.dart';
import 'package:shop_app/features/customer/screens/order/order_tracking_screen.dart';
import 'package:shop_app/features/customer/screens/order/widgets/order_bottom_action_bar.dart';
import 'package:shop_app/features/customer/screens/order/widgets/order_progress_bar.dart';
import 'package:shop_app/features/customer/screens/product-details/product_detail.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/formatters/formatter.dart';
import 'package:shop_app/utils/formatters/order_status_formatter.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order});

  final OrderModel order;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late final OrderController controller;
  late final OrderTrackingController trackingController;

  @override
  void initState() {
    super.initState();

    controller = Get.isRegistered<OrderController>()
        ? Get.find<OrderController>()
        : Get.put(OrderController());

    trackingController = Get.isRegistered<OrderTrackingController>()
        ? Get.find<OrderTrackingController>()
        : Get.put(OrderTrackingController());

    trackingController.trackOrder(widget.order.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Chi tiết đơn hàng',
          style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
        ),
        backgroundColor: TColors.primary,
      ),
      body: Obx(() {
        final order = trackingController.order.value ?? widget.order;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SizedBox(height: 20),

              OrderProgressBar(status: order.status),

              const SizedBox(height: 20),

              GestureDetector(
                onTap: () => Get.to(() => OrderTrackingScreen(orderId: order.id)),
                child: Text(
                  'Theo dõi đơn hàng',
                  style: Theme.of(context).textTheme.bodySmall!.apply(
                    color: Colors.black,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.green,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              /// ORDER INFO
              RoundedContainer(
                padding: const EdgeInsets.all(16),
                showBorder: true,
                borderColor: TColors.grey,
                child: Column(
                  children: [
                    _statusRow('Xử lý đơn hàng', OrderStatusFormatter.orderProcessing(order)),
                    _statusRow('Vận chuyển', OrderStatusFormatter.shipping(order)),
                    _statusRow('Thanh toán', OrderStatusFormatter.payment(order)),
                    _statusRow('Hoàn trả', OrderStatusFormatter.returned(order)),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              /// PRODUCTS LIST
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: order.items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, index) {
                  final item = order.items[index];

                  return RoundedContainer(
                    padding: const EdgeInsets.all(10),
                    borderColor: TColors.grey,
                    showBorder: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _openProductDetail(item.productId),
                      child: Row(
                        children: [
                          /// IMAGE
                          Container(
                            width: 90,
                            height: 110,
                            decoration: BoxDecoration(
                              color: const Color.fromARGB(255, 236, 235, 235),
                              borderRadius: BorderRadius.circular(10),
                              image: item.image != null && item.image!.isNotEmpty
                                  ? DecorationImage(
                                      image: NetworkImage(item.image!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                          ),

                          const SizedBox(width: 12),

                          /// INFO
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title ?? '',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),

                                const SizedBox(height: 4),

                                if (item.selectedVariation != null &&
                                    item.selectedVariation!.isNotEmpty)
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text.rich(
                                          TextSpan(
                                            children: item.selectedVariation!.entries
                                                .map(
                                                  (e) => TextSpan(
                                                    children: [
                                                      TextSpan(
                                                        text: '${e.key}: ',
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          color: Colors.black,
                                                        ),
                                                      ),
                                                      TextSpan(
                                                        text: '${e.value}  ',
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          color: Colors.black,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                  ),

                                const SizedBox(height: 4),

                                Text(
                                  'Số lượng: ${item.quantity}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  TFormatter.formatVND(item.price),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 20),

              /// TOTAL
              RoundedContainer(
                padding: const EdgeInsets.all(16),
                showBorder: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tổng tiền:',
                      style: Theme.of(context).textTheme.headlineSmall!.apply(color: Colors.black),
                    ),
                    Text(
                      TFormatter.formatVND(order.totalAmount),
                      style: Theme.of(context).textTheme.titleLarge!.apply(color: Colors.green),
                    ),
                  ],
                ),
              ),

              if (OrderStatusFormatter.isCancelled(order))
                RoundedContainer(
                  padding: const EdgeInsets.all(12),
                  showBorder: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Đơn hàng đã bị huỷ',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 5),
                      Text('Lý do: ${order.cancelReason ?? "Không có"}'),
                    ],
                  ),
                ),

              const SizedBox(height: 20),

              if (OrderStatusFormatter.isDelivered(order))
                RoundedContainer(
                  padding: const EdgeInsets.all(16),
                  showBorder: true,
                  borderColor: Colors.green.shade200,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green, size: 28),
                      const SizedBox(width: 12),
                      const Text(
                        'Đã giao hàng thành công',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else if (order.status != OrderStatus.cancelled)
                SizedBox(
                  width: 200,
                  child: OutlinedButton(
                    onPressed: () => controller.showCancelDialog(context, order),
                    child: const Text('Huỷ đơn hàng', style: TextStyle(color: Colors.red)),
                  ),
                ),
            ],
          ),
        );
      }),

      /// BOTTOM ACTION BAR
      bottomNavigationBar: Obx(() {
        final order = trackingController.order.value ?? widget.order;

        if (!OrderStatusFormatter.isDelivered(order)) {
          return const SizedBox.shrink();
        }

        return SizedBox(height: 120, child: OrderBottomActionBar(order: order));
      }),
    );
  }

  Widget _statusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductDetail(String productId) async {
    final id = productId.trim();

    if (id.isEmpty) {
      Get.snackbar('Không thể mở sản phẩm', 'Không tìm thấy mã sản phẩm.');
      return;
    }

    try {
      final product = await ProductController.instance.getProductById(id);

      if (!mounted) return;

      if (product == null) {
        Get.snackbar(
          'Sản phẩm không khả dụng',
          'Sản phẩm đã bị xóa, ẩn hoặc không còn được phép hiển thị.',
        );
        return;
      }

      Get.to(() => ProductDetail(product: product));
    } catch (e) {
      if (!mounted) return;

      Get.snackbar('Lỗi', 'Không thể mở chi tiết sản phẩm: $e');
    }
  }
}
