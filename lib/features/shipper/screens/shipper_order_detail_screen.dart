import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/shipper_orders_controller.dart';
import '../models/shipper_order_model.dart';

class ShipperOrderDetailScreen extends StatelessWidget {
  final ShipperOrderModel order;
  final ShipperOrdersController controller;

  const ShipperOrderDetailScreen({super.key, required this.order, required this.controller});

  static const Color _primary = Color(0xFFFF6B00);
  static const Color _text = Color(0xFF111827);
  static const Color _muted = Color(0xFF6B7280);

  ShipperOrderModel get _currentOrder {
    return controller.orders.firstWhere((item) => item.id == order.id, orElse: () => order);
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

  DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.tryParse(value?.toString() ?? '');
  }

  String _shippingStatusLabel(String status) {
    switch (status) {
      case 'awaitingPickup':
        return 'Chờ Shipper lấy hàng';
      case 'pickedUp':
        return 'Đã lấy hàng';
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
        return 'Đang hoàn hàng về Shop';
      case 'returned':
        return 'Đã hoàn hàng về Shop';
      default:
        return status;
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

  String _paymentStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'Đã thanh toán';
      case 'unpaid':
        return 'Chưa thanh toán';
      case 'refundPending':
        return 'Chờ hoàn tiền';
      case 'refunded':
        return 'Đã hoàn tiền';
      default:
        return status;
    }
  }

  Widget _section({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: _text, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'Chưa cập nhật' : value,
              style: const TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShippingInfo(ShipperOrderModel currentOrder) {
    return _section(
      title: 'Thông tin giao hàng',
      child: Column(
        children: [
          _infoRow('Người nhận', currentOrder.recipientName),
          _infoRow('Số điện thoại', currentOrder.recipientPhone),
          _infoRow('Địa chỉ', currentOrder.recipientAddress),
          _infoRow('Mã cửa hàng', currentOrder.shopId),
        ],
      ),
    );
  }

  Widget _buildItems(ShipperOrderModel currentOrder) {
    return _section(
      title: 'Sản phẩm (${currentOrder.itemCount})',
      child: Column(
        children: currentOrder.items.map((item) {
          final variationText = item.selectedVariation.entries
              .map((entry) => '${entry.key}: ${entry.value}')
              .join(' · ');

          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 66,
                    height: 66,
                    color: const Color(0xFFF3F4F6),
                    child: item.image.isNotEmpty
                        ? Image.network(
                            item.image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.image_not_supported_outlined, color: Colors.grey),
                          )
                        : const Icon(Icons.image_outlined, color: Colors.grey),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (variationText.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(variationText, style: const TextStyle(color: _muted, fontSize: 11)),
                      ],
                      const SizedBox(height: 5),
                      Text('SKU: ${item.sku}', style: const TextStyle(color: _muted, fontSize: 11)),
                      const SizedBox(height: 5),
                      Text(
                        '${_money(item.price)} × ${item.quantity}',
                        style: const TextStyle(
                          color: _primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPayment(ShipperOrderModel currentOrder) {
    return _section(
      title: 'Thông tin thanh toán',
      child: Column(
        children: [
          _infoRow('Phương thức', currentOrder.paymentMethod.toUpperCase()),
          _infoRow('Trạng thái', _paymentStatusLabel(currentOrder.paymentStatus)),
          const Divider(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng tiền đơn hàng',
                  style: TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                _money(currentOrder.totalAmount),
                style: const TextStyle(color: _primary, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (currentOrder.isCod && !currentOrder.isPaid) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Cần thu COD: ${_money(currentOrder.totalAmount)}',
                style: const TextStyle(
                  color: Color(0xFFEA580C),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeline(ShipperOrderModel currentOrder) {
    final timeline = [...currentOrder.timeline];

    timeline.sort((a, b) {
      final dateA = _parseDate(a['time']) ?? DateTime(2000);
      final dateB = _parseDate(b['time']) ?? DateTime(2000);
      return dateA.compareTo(dateB);
    });

    return _section(
      title: 'Lịch sử đơn hàng',
      child: timeline.isEmpty
          ? const Text('Chưa có lịch sử xử lý.', style: TextStyle(color: _muted, fontSize: 12))
          : Column(
              children: timeline.map((item) {
                final status = (item['status'] ?? '').toString();
                final title = (item['title'] ?? status).toString();
                final reason = (item['reason'] ?? '').toString();
                final time = _parseDate(item['time']);

                final isShipping = item['type'] == 'shipping';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: isShipping
                              ? _shippingStatusColor((item['shippingStatus'] ?? status).toString())
                              : const Color(0xFF2563EB),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: _text,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (time != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _date(time),
                                style: const TextStyle(color: _muted, fontSize: 11),
                              ),
                            ],
                            if (reason.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                'Lý do: $reason',
                                style: const TextStyle(color: Colors.red, fontSize: 11),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Future<String?> _requestReason({required String title, required String hint}) async {
    final textController = TextEditingController();

    final result = await Get.dialog<String>(
      AlertDialog(
        title: Text(title),
        content: TextField(
          controller: textController,
          maxLines: 3,
          autofocus: true,
          decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              final value = textController.text.trim();

              if (value.isEmpty) {
                Get.snackbar(
                  'Thiếu thông tin',
                  'Vui lòng nhập lý do.',
                  snackPosition: SnackPosition.BOTTOM,
                );
                return;
              }

              Get.back(result: value);
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

    textController.dispose();

    return result;
  }

  Future<void> _performAction({
    required String status,
    required String confirmation,
    bool requireReason = false,
    String reasonTitle = 'Nhập lý do',
    String reasonHint = 'Nhập lý do...',
  }) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Xác nhận thao tác'),
        content: Text(confirmation),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Quay lại')),
          ElevatedButton(onPressed: () => Get.back(result: true), child: const Text('Xác nhận')),
        ],
      ),
    );

    if (confirmed != true) return;

    String? reason;

    if (requireReason) {
      reason = await _requestReason(title: reasonTitle, hint: reasonHint);

      if (reason == null || reason.trim().isEmpty) return;
    }

    final success = await controller.updateShippingStatus(
      order: _currentOrder,
      newStatus: status,
      reason: reason,
    );

    if (success) {
      await controller.loadOrders();
    }
  }

  Widget _actionButton({
    required String label,
    required String status,
    required String confirmation,
    IconData? icon,
    Color color = _primary,
    bool requireReason = false,
    String reasonTitle = 'Nhập lý do',
    String reasonHint = 'Nhập lý do...',
    bool outlined = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: outlined
          ? OutlinedButton.icon(
              onPressed: () => _performAction(
                status: status,
                confirmation: confirmation,
                requireReason: requireReason,
                reasonTitle: reasonTitle,
                reasonHint: reasonHint,
              ),
              icon: Icon(icon ?? Icons.check),
              label: Text(label),
              style: OutlinedButton.styleFrom(
                foregroundColor: color,
                side: BorderSide(color: color),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            )
          : ElevatedButton.icon(
              onPressed: () => _performAction(
                status: status,
                confirmation: confirmation,
                requireReason: requireReason,
                reasonTitle: reasonTitle,
                reasonHint: reasonHint,
              ),
              icon: Icon(icon ?? Icons.check),
              label: Text(label),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
    );
  }

  Widget _buildActions(ShipperOrderModel currentOrder) {
    final status = currentOrder.shippingStatus;

    final actions = <Widget>[];

    switch (status) {
      case 'awaitingPickup':
        actions.add(
          _actionButton(
            label: 'Xác nhận đã lấy hàng',
            status: 'pickedUp',
            confirmation: 'Bạn xác nhận đã nhận hàng từ cửa hàng?',
            icon: Icons.inventory_2_outlined,
          ),
        );
        break;

      case 'pickedUp':
        actions.add(
          _actionButton(
            label: 'Bắt đầu vận chuyển',
            status: 'inTransit',
            confirmation: 'Bạn xác nhận đơn hàng đang được vận chuyển?',
            icon: Icons.local_shipping_outlined,
          ),
        );
        break;

      case 'inTransit':
        actions.add(
          _actionButton(
            label: 'Đang giao đến khách hàng',
            status: 'outForDelivery',
            confirmation: 'Bạn xác nhận đã đến bước giao hàng cho khách?',
            icon: Icons.delivery_dining,
          ),
        );
        break;

      case 'outForDelivery':
        actions.addAll([
          _actionButton(
            label: currentOrder.isCod && !currentOrder.isPaid
                ? 'Giao thành công và đã thu COD'
                : 'Xác nhận giao thành công',
            status: 'delivered',
            confirmation: currentOrder.isCod && !currentOrder.isPaid
                ? 'Bạn xác nhận đã giao hàng và thu đủ '
                      '${_money(currentOrder.totalAmount)} từ khách hàng?'
                : 'Bạn xác nhận đã giao hàng thành công cho khách?',
            icon: Icons.check_circle_outline,
          ),
          const SizedBox(height: 10),
          _actionButton(
            label: 'Giao hàng thất bại',
            status: 'deliveryFailed',
            confirmation: 'Bạn xác nhận lần giao hàng này không thành công?',
            icon: Icons.error_outline,
            color: const Color(0xFFDC2626),
            requireReason: true,
            reasonTitle: 'Lý do giao hàng thất bại',
            reasonHint: 'Ví dụ: Không liên hệ được khách hàng...',
            outlined: true,
          ),
          const SizedBox(height: 10),
          _actionButton(
            label: 'Khách từ chối nhận hàng',
            status: 'customerRefused',
            confirmation: 'Bạn xác nhận khách hàng đã từ chối nhận đơn hàng?',
            icon: Icons.person_off_outlined,
            color: const Color(0xFFDC2626),
            requireReason: true,
            reasonTitle: 'Lý do khách từ chối',
            reasonHint: 'Nhập lý do khách từ chối nhận hàng...',
            outlined: true,
          ),
        ]);
        break;

      case 'deliveryFailed':
        actions.addAll([
          _actionButton(
            label: 'Thử giao hàng lại',
            status: 'outForDelivery',
            confirmation: 'Bạn xác nhận tiếp tục giao đơn hàng này?',
            icon: Icons.replay,
          ),
          const SizedBox(height: 10),
          _actionButton(
            label: 'Bắt đầu hoàn hàng',
            status: 'returning',
            confirmation: 'Bạn xác nhận bắt đầu hoàn đơn hàng về cửa hàng?',
            icon: Icons.keyboard_return,
            color: const Color(0xFFDC2626),
            outlined: true,
          ),
        ]);
        break;

      case 'customerRefused':
        actions.add(
          _actionButton(
            label: 'Bắt đầu hoàn hàng về Shop',
            status: 'returning',
            confirmation: 'Bạn xác nhận đã bắt đầu vận chuyển hàng về cửa hàng?',
            icon: Icons.keyboard_return,
          ),
        );
        break;

      case 'returning':
        actions.add(
          _actionButton(
            label: 'Xác nhận đã hoàn hàng',
            status: 'returned',
            confirmation: 'Bạn xác nhận đã bàn giao lại hàng cho cửa hàng?',
            icon: Icons.assignment_turned_in_outlined,
          ),
        );
        break;
    }

    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: actions),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final currentOrder = _currentOrder;
      final statusColor = _shippingStatusColor(currentOrder.shippingStatus);

      return Scaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text(
            'Chi tiết đơn hàng',
            style: TextStyle(color: _text, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          iconTheme: const IconThemeData(color: _text),
        ),
        bottomNavigationBar: _buildActions(currentOrder),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _section(
              title: 'Đơn hàng #${currentOrder.formattedOrderId}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _shippingStatusLabel(currentOrder.shippingStatus),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _infoRow('Ngày đặt', _date(currentOrder.orderDate)),
                  _infoRow(
                    'Ngày giao dự kiến',
                    currentOrder.deliveryDate != null ? _date(currentOrder.deliveryDate!) : '',
                  ),
                ],
              ),
            ),
            _buildShippingInfo(currentOrder),
            _buildItems(currentOrder),
            _buildPayment(currentOrder),
            _buildTimeline(currentOrder),
            if (currentOrder.deliveryFailureReason != null &&
                currentOrder.deliveryFailureReason!.trim().isNotEmpty)
              _section(
                title: 'Lý do giao hàng thất bại',
                child: Text(
                  currentOrder.deliveryFailureReason!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            if (currentOrder.customerRefusalReason != null &&
                currentOrder.customerRefusalReason!.trim().isNotEmpty)
              _section(
                title: 'Lý do khách từ chối',
                child: Text(
                  currentOrder.customerRefusalReason!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            const SizedBox(height: 16),
          ],
        ),
      );
    });
  }
}
