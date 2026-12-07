import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

import '../../controllers/seller_orders_controller.dart';
import '../../models/seller_order_model.dart';
import 'seller_order_detail_screen.dart';

class SellerOrdersScreen extends StatefulWidget {
  final String shopId;

  const SellerOrdersScreen({super.key, required this.shopId});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  late final SellerOrdersController controller;

  static const Color _primary = Color(0xFF002991);
  static const Color _background = Color(0xFFF7F8FA);

  @override
  void initState() {
    super.initState();

    controller = Get.put(SellerOrdersController(shopId: widget.shopId), tag: widget.shopId);
  }

  @override
  void dispose() {
    if (Get.isRegistered<SellerOrdersController>(tag: widget.shopId)) {
      Get.delete<SellerOrdersController>(tag: widget.shopId);
    }

    super.dispose();
  }

  String _formatMoney(num amount) {
    final value = amount.round().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < value.length; i++) {
      buffer.write(value[i]);

      final remaining = value.length - i - 1;

      if (remaining > 0 && remaining % 3 == 0) {
        buffer.write('.');
      }
    }

    return '${buffer.toString()} đ';
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');

    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Chờ xác nhận';
      case 'confirmed':
        return 'Đã xác nhận';
      case 'processing':
        return 'Đang chuẩn bị';
      case 'readyForPickup':
        return 'Chờ bàn giao Shipper';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return const Color(0xFFF59E0B);
      case 'confirmed':
        return const Color(0xFF2563EB);
      case 'processing':
        return const Color(0xFF7C3AED);
      case 'readyForPickup':
        return const Color(0xFF0891B2);
      case 'cancelled':
        return const Color(0xFFDC2626);
      default:
        return Colors.grey;
    }
  }

  /// Trạng thái xử lý đơn hàng do Seller quản lý.
  /// Giữ đúng nhãn và màu với badge trạng thái trong SellerOrderDetailScreen.
  String _displayOrderStatus(SellerOrderModel order) {
    return _statusLabel(order.orderStatus);
  }

  Color _displayOrderStatusColor(SellerOrderModel order) {
    return _statusColor(order.orderStatus);
  }

  /// Trạng thái vận chuyển do Shipper quản lý.
  /// Hiển thị riêng, không ghi đè orderStatus của Seller.
  String _shippingStatusLabel(String status) {
    switch (status) {
      case 'awaitingPickup':
        return 'Chờ Shipper đến lấy hàng';
      case 'pickedUp':
        return 'Shipper đã lấy hàng';
      case 'inTransit':
        return 'Đang vận chuyển';
      case 'outForDelivery':
        return 'Đang giao đến khách hàng';
      case 'delivered':
        return 'Đã giao thành công';
      case 'deliveryFailed':
        return 'Giao hàng không thành công';
      case 'customerRefused':
        return 'Khách từ chối nhận hàng';
      case 'returning':
        return 'Shipper đang hoàn hàng về Shop';
      case 'returned':
        return 'Đã hoàn hàng về Shop';
      default:
        return 'Chưa cập nhật';
    }
  }

  String? _returnStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Chờ Seller xác nhận hàng hoàn';
      case 'restocked':
        return 'Seller đã nhận lại hàng vào kho';
      case 'discarded':
        return 'Seller đã xác nhận loại bỏ hàng hoàn';
      default:
        return null;
    }
  }

  Color _shippingStatusColor(String status) {
    switch (status) {
      case 'awaitingPickup':
        return const Color(0xFFF59E0B);
      case 'pickedUp':
      case 'inTransit':
        return const Color(0xFF2563EB);
      case 'outForDelivery':
        return const Color(0xFF7C3AED);
      case 'delivered':
        return const Color(0xFF16A34A);
      case 'deliveryFailed':
      case 'customerRefused':
        return const Color(0xFFDC2626);
      case 'returning':
        return const Color(0xFF0891B2);
      case 'returned':
        return const Color(0xFF2563EB);
      default:
        return Colors.grey;
    }
  }

  Widget _buildFilter() {
    const filters = [
      SellerOrderFilter.all,
      SellerOrderFilter.pending,
      SellerOrderFilter.confirmed,
      SellerOrderFilter.processing,
      SellerOrderFilter.readyForPickup,
      SellerOrderFilter.cancelled,
    ];

    const labels = {
      SellerOrderFilter.all: 'Tất cả',
      SellerOrderFilter.pending: 'Chờ xác nhận',
      SellerOrderFilter.confirmed: 'Đã xác nhận',
      SellerOrderFilter.processing: 'Đang chuẩn bị',
      SellerOrderFilter.readyForPickup: 'Chờ bàn giao',
      SellerOrderFilter.cancelled: 'Đã hủy',
    };

    return SizedBox(
      height: 44,
      child: Obx(() {
        final selectedFilter = controller.selectedFilter.value;
        final currentOrders = controller.orders.toList();

        return ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: filters.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final filter = filters[index];
            final selected = selectedFilter == filter;

            final count = filter == SellerOrderFilter.all
                ? currentOrders.length
                : currentOrders.where((order) => order.orderStatus == filter.name).length;
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => controller.setFilter(filter),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected ? _primary : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: selected ? _primary : const Color(0xFFE5E7EB)),
                ),
                child: Center(
                  child: Text(
                    '${labels[filter]} ($count)',
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF374151),
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      }),
    );
  }

  Widget _buildOrderCard(SellerOrderModel order) {
    final color = _displayOrderStatusColor(order);
    final returnLabel = _returnStatusLabel(order.returnStatus);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Get.to(() => SellerOrderDetailScreen(order: order, controller: controller));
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
                    order.formattedOrderId,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _displayOrderStatus(order),
                    style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _formatDate(order.orderDate),
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 92,
                  child: Text(
                    'Vận chuyển',
                    style: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                  ),
                ),
                Expanded(
                  child: Text(
                    _shippingStatusLabel(order.shippingStatus),
                    style: TextStyle(
                      color: _shippingStatusColor(order.shippingStatus),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (returnLabel != null) ...[
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(
                    width: 92,
                    child: Text(
                      'Hàng hoàn',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      returnLabel,
                      style: TextStyle(
                        color: order.returnStatus == 'pending'
                            ? const Color(0xFFF59E0B)
                            : order.returnStatus == 'restocked'
                            ? const Color(0xFF16A34A)
                            : const Color(0xFF6B7280),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const Divider(height: 22),
            Row(
              children: [
                const Icon(Icons.inventory_2_outlined, size: 17, color: Color(0xFF6B7280)),
                const SizedBox(width: 7),
                Text('${order.itemCount} sản phẩm', style: const TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  _formatMoney(order.itemsSubtotal),
                  style: const TextStyle(
                    color: _primary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.payment_outlined, size: 16, color: Color(0xFF6B7280)),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    order.paymentMethod.toUpperCase(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                ),
                const Text(
                  'Chi tiết đơn hàng',
                  style: TextStyle(color: _primary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.chevron_right, color: _primary, size: 18),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return Obx(() {
      final isLoading = controller.isLoading.value;
      final hasError = controller.hasError.value;
      final errorMessage = controller.errorMessage.value;
      final selectedFilter = controller.selectedFilter.value;
      final allOrders = controller.orders.toList();

      if (isLoading) {
        return const Center(child: CircularProgressIndicator());
      }

      if (hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42, color: Colors.red),
                const SizedBox(height: 12),
                const Text('Không thể tải danh sách đơn hàng.', textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  errorMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                TextButton(onPressed: controller.loadOrders, child: const Text('Thử lại')),
              ],
            ),
          ),
        );
      }

      final orders = allOrders.where((order) {
        if (selectedFilter == SellerOrderFilter.all) {
          return true;
        }

        return order.orderStatus == selectedFilter.name;
      }).toList();

      if (orders.isEmpty) {
        return RefreshIndicator(
          onRefresh: controller.loadOrders,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 120),
              Icon(Icons.receipt_long_outlined, size: 56, color: Color(0xFF9CA3AF)),
              SizedBox(height: 12),
              Center(
                child: Text(
                  'Chưa có đơn hàng nào',
                  style: TextStyle(color: Color(0xFF6B7280), fontSize: 14),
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
    return SellerScaffold(
      title: 'Quản lý đơn hàng',
      backgroundColor: _background,
      appBarBackgroundColor: TColors.primarySeller,
      appBarForegroundColor: Colors.white,
      automaticallyImplyLeading: false,
      body: Column(
        children: [
          const SizedBox(height: 12),
          _buildFilter(),
          const SizedBox(height: 12),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}
