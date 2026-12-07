import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/shipper_orders_controller.dart';
import '../models/shipper_order_model.dart';
import 'shipper_order_detail_screen.dart';

class ShipperOrdersScreen extends StatefulWidget {
  const ShipperOrdersScreen({super.key});

  @override
  State<ShipperOrdersScreen> createState() => _ShipperOrdersScreenState();
}

class _ShipperOrdersScreenState extends State<ShipperOrdersScreen> {
  late final ShipperOrdersController controller;

  static const Color _primary = Color(0xFFFF6B00);
  static const Color _background = Color(0xFFF7F8FA);
  static const Color _text = Color(0xFF111827);
  static const Color _muted = Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();

    controller = Get.put(ShipperOrdersController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<ShipperOrdersController>()) {
      Get.delete<ShipperOrdersController>();
    }

    super.dispose();
  }

  String _money(num value) {
    final text = value.round().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);

      final remaining = text.length - i - 1;

      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
    }

    return '${buffer.toString()} đ';
  }

  String _date(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');

    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'awaitingPickup':
        return 'Chờ lấy hàng';
      case 'pickedUp':
        return 'Đã lấy hàng';
      case 'inTransit':
        return 'Đang vận chuyển';
      case 'outForDelivery':
        return 'Đang giao khách';
      case 'delivered':
        return 'Đã giao thành công';
      case 'deliveryFailed':
        return 'Giao thất bại';
      case 'customerRefused':
        return 'Khách từ chối';
      case 'returning':
        return 'Đang hoàn hàng';
      case 'returned':
        return 'Đã hoàn hàng';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'awaitingPickup':
        return const Color(0xFFF59E0B);
      case 'pickedUp':
      case 'inTransit':
        return const Color(0xFF2563EB);
      case 'outForDelivery':
        return const Color(0xFF7C3AED);
      case 'delivered':
      case 'returned':
        return const Color(0xFF16A34A);
      case 'deliveryFailed':
      case 'customerRefused':
        return const Color(0xFFDC2626);
      case 'returning':
        return const Color(0xFF0891B2);
      default:
        return Colors.grey;
    }
  }

  Widget _buildOrderCard(ShipperOrderModel order) {
    final statusColor = _statusColor(order.shippingStatus);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Get.to(() => ShipperOrderDetailScreen(order: order, controller: controller));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Đơn hàng #${order.formattedOrderId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _text, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(order.shippingStatus),
                    style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.access_time, size: 15, color: _muted),
                const SizedBox(width: 6),
                Text(_date(order.orderDate), style: const TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
            const Divider(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.person_outline, size: 18, color: _muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.recipientName.isEmpty
                            ? 'Chưa có tên người nhận'
                            : order.recipientName,
                        style: const TextStyle(
                          color: _text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        order.recipientPhone.isEmpty
                            ? 'Chưa có số điện thoại'
                            : order.recipientPhone,
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 18, color: _muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.recipientAddress.isEmpty
                        ? 'Chưa có địa chỉ giao hàng'
                        : order.recipientAddress,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                const Icon(Icons.inventory_2_outlined, size: 17, color: _muted),
                const SizedBox(width: 7),
                Text('${order.itemCount} sản phẩm', style: const TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  order.isCod ? 'COD' : order.paymentMethod.toUpperCase(),
                  style: const TextStyle(color: _muted, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 10),
                Text(
                  _money(order.totalAmount),
                  style: const TextStyle(
                    color: _primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Chi tiết đơn hàng',
                    style: TextStyle(color: _primary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(width: 3),
                  Icon(Icons.chevron_right, color: _primary, size: 18),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.hasError.value) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 42),
                const SizedBox(height: 12),
                const Text('Không thể tải danh sách đơn hàng.', textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  controller.errorMessage.value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                TextButton(onPressed: controller.loadOrders, child: const Text('Thử lại')),
              ],
            ),
          ),
        );
      }

      final orders = controller.orders.toList();

      if (orders.isEmpty) {
        return RefreshIndicator(
          onRefresh: controller.loadOrders,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 130),
              Icon(Icons.local_shipping_outlined, size: 58, color: Color(0xFF9CA3AF)),
              SizedBox(height: 12),
              Center(
                child: Text(
                  'Hiện chưa có đơn hàng cần giao.',
                  style: TextStyle(color: _muted, fontSize: 14),
                ),
              ),
            ],
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: controller.loadOrders,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            return _buildOrderCard(orders[index]);
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        // Thêm nút leading thủ công ở đây
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: _text),
          onPressed: () => Get.back(), // Hoặc Navigator.pop(context)
        ),
        title: const Text(
          'Quản lý giao hàng',
          style: TextStyle(color: _text, fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: controller.loadOrders,
            icon: const Icon(Icons.refresh, color: _text),
          ),
        ],
      ),
      body: Column(
        children: [
          Obx(
            () => Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                '${controller.orders.length} đơn hàng đang chờ xử lý',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}
