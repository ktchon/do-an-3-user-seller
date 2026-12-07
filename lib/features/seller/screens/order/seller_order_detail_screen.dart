import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/seller_orders_controller.dart';
import '../../models/seller_order_model.dart';

class SellerOrderDetailScreen extends StatelessWidget {
  final SellerOrderModel order;
  final SellerOrdersController controller;

  const SellerOrderDetailScreen({super.key, required this.order, required this.controller});

  static const Color _primary = Color(0xFF002991);
  static const Color _text = Color(0xFF111827);
  static const Color _muted = Color(0xFF6B7280);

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

  String _addressValue(SellerOrderModel currentOrder, String key) {
    final address = currentOrder.address;
    if (address == null) return '';

    return (address[key] ?? '').toString();
  }

  Widget _buildCustomer(SellerOrderModel currentOrder) {
    final name = _addressValue(currentOrder, 'Name');
    final phone = _addressValue(currentOrder, 'PhoneNumber');

    final street = _addressValue(currentOrder, 'Street');
    final city = _addressValue(currentOrder, 'City');
    final state = _addressValue(currentOrder, 'State');
    final country = _addressValue(currentOrder, 'Country');

    final addressParts = [
      street,
      city,
      state,
      country,
    ].where((part) => part.trim().isNotEmpty).toList();

    return _section(
      title: 'Thông tin giao hàng',
      child: Column(
        children: [
          _infoRow('Người nhận', name),
          _infoRow('Số điện thoại', phone),
          _infoRow('Địa chỉ', addressParts.join(', ')),
        ],
      ),
    );
  }

  Widget _buildItems(SellerOrderModel currentOrder) {
    return _section(
      title: 'Sản phẩm (${currentOrder.itemCount})',
      child: Column(
        children: currentOrder.items.map((item) {
          final variation = item.selectedVariation ?? {};

          final variationText = variation.entries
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
                    child: item.image != null && item.image!.isNotEmpty
                        ? Image.network(
                            item.image!,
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

  Widget _buildPayment(SellerOrderModel currentOrder) {
    return _section(
      title: 'Thanh toán',
      child: Column(
        children: [
          _infoRow('Phương thức', currentOrder.paymentMethod.toUpperCase()),
          _infoRow('Trạng thái', _paymentStatusText(currentOrder.paymentStatus)),
          _infoRow(
            'Mã thanh toán',
            currentOrder.paymentNote.trim().isNotEmpty
                ? currentOrder.paymentNote
                : currentOrder.paymentMethod.toUpperCase() == 'COD'
                ? 'Không áp dụng (COD)'
                : 'Chưa cập nhật',
          ),
          const Divider(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng tiền sản phẩm',
                  style: TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                _money(currentOrder.itemsSubtotal),
                style: const TextStyle(color: _primary, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Tổng tiền trên là giá trị sản phẩm thuộc cửa hàng này, '
            'không bao gồm phí vận chuyển hoặc khoản phí cấp đơn hàng.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeline(SellerOrderModel currentOrder) {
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
                final title = (item['title'] ?? _statusLabel(status)).toString();
                final time = _parseDate(item['time']);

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
                          color: _statusColor(status),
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

  Future<void> _cancelOrder(SellerOrderModel currentOrder) async {
    final reasonController = TextEditingController();

    final reason = await Get.dialog<String>(
      AlertDialog(
        title: const Text('Hủy đơn hàng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Vui lòng nhập lý do hủy đơn hàng.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Nhập lý do hủy...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Đóng')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final value = reasonController.text.trim();

              if (value.isEmpty) {
                Get.snackbar(
                  'Thiếu thông tin',
                  'Vui lòng nhập lý do hủy đơn.',
                  snackPosition: SnackPosition.BOTTOM,
                );
                return;
              }

              Get.back(result: value);
            },
            child: const Text('Xác nhận hủy'),
          ),
        ],
      ),
    );

    reasonController.dispose();

    if (reason == null || reason.trim().isEmpty) return;

    final success = await controller.updateStatus(currentOrder, 'cancelled', cancelReason: reason);

    if (success) Get.back();
  }

  Future<void> _performAction({
    required SellerOrderModel currentOrder,
    required String status,
    required String confirmation,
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

    final success = await controller.updateStatus(currentOrder, status);

    if (success) Get.back();
  }

  Widget _buildActions(SellerOrderModel currentOrder) {
    if (currentOrder.orderStatus == 'cancelled' || currentOrder.orderStatus == 'readyForPickup') {
      return const SizedBox.shrink();
    }

    String? nextStatus;
    String? actionLabel;
    String? confirmation;

    if (currentOrder.canConfirm) {
      nextStatus = 'confirmed';
      actionLabel = 'Xác nhận đơn hàng';
      confirmation = 'Bạn xác nhận tiếp nhận và xử lý đơn hàng này?';
    } else if (currentOrder.canPrepare) {
      nextStatus = 'processing';
      actionLabel = 'Bắt đầu chuẩn bị hàng';
      confirmation = 'Xác nhận chuyển đơn hàng sang trạng thái đang chuẩn bị?';
    } else if (currentOrder.canReadyForPickup) {
      nextStatus = 'readyForPickup';
      actionLabel = 'Sẵn sàng bàn giao';
      confirmation = 'Bạn xác nhận đã chuẩn bị xong hàng và sẵn sàng bàn giao cho Shipper?';
    }

    if (nextStatus == null) return const SizedBox.shrink();

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        ),
        child: Row(
          children: [
            if (currentOrder.canCancel) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _cancelOrder(currentOrder),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: const Text('Hủy đơn'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: () => _performAction(
                  currentOrder: currentOrder,
                  status: nextStatus!,
                  confirmation: confirmation!,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: Text(actionLabel!),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: Color(0xFF002991),
        title: const Text(
          'Chi tiết đơn hàng',
          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      bottomNavigationBar: Obx(() {
        final currentOrder = _currentOrder;

        if (currentOrder.isReturnPending) {
          return _buildReturnActions(currentOrder);
        }

        return _buildActions(currentOrder);
      }),
      body: Obx(() {
        final currentOrder = _currentOrder;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildLiveOrderStatus(currentOrder),
            _buildCustomer(currentOrder),
            _buildItems(currentOrder),
            _buildPayment(currentOrder),
            _buildTimeline(currentOrder),
            if (currentOrder.cancelReason != null && currentOrder.cancelReason!.trim().isNotEmpty)
              _section(
                title: 'Lý do hủy đơn',
                child: Text(
                  currentOrder.cancelReason!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            const SizedBox(height: 16),
          ],
        );
      }),
    );
  }

  String _paymentStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return 'Đã nhận thanh toán';

      case 'pending':
        return 'Chờ thanh toán';

      case 'unpaid':
        return 'Chưa thanh toán';

      case 'failed':
        return 'Thanh toán thất bại';

      case 'refunded':
        return 'Đã hoàn tiền';

      default:
        return status.toUpperCase();
    }
  }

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
        return 'Đang hoàn hàng về Shop';
      case 'returned':
        return 'Đã hoàn hàng về Shop';
      default:
        return 'Chưa cập nhật';
    }
  }

  SellerOrderModel get _currentOrder {
    final currentOrders = controller.orders.toList();

    return currentOrders.firstWhere((item) => item.id == order.id, orElse: () => order);
  }

  Future<void> _resolveReturn(SellerOrderModel currentOrder, String decision) async {
    final isRestocked = decision == 'restocked';

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: Text(isRestocked ? 'Xác nhận nhận lại hàng' : 'Xác nhận loại bỏ hàng'),
        content: Text(
          isRestocked
              ? 'Xác nhận hàng đã được kiểm tra và có thể nhập lại kho? '
                    'Tồn kho sẽ được cộng lại theo từng sản phẩm và biến thể.'
              : 'Xác nhận hàng hoàn không thể tiếp tục kinh doanh? '
                    'Hàng sẽ không được cộng lại vào tồn kho.',
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Quay lại')),
          ElevatedButton(
            onPressed: () => Get.back(result: true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isRestocked ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await controller.resolveReturnedOrder(currentOrder, decision);

    if (success) {
      Get.back();
    }
  }

  Widget _buildReturnActions(SellerOrderModel currentOrder) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Shipper đã bàn giao hàng hoàn. Vui lòng kiểm tra hàng '
              'trước khi xác nhận phương án xử lý.',
              style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _resolveReturn(currentOrder, 'discarded'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFDC2626)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('Loại bỏ hàng'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _resolveReturn(currentOrder, 'restocked'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: const Text('Nhận lại hàng'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveOrderStatus(SellerOrderModel currentOrder) {
    final statusColor = currentOrder.returnStatus == 'pending'
        ? const Color(0xFFF59E0B)
        : currentOrder.returnStatus == 'restocked'
        ? const Color(0xFF16A34A)
        : currentOrder.returnStatus == 'discarded'
        ? const Color(0xFF6B7280)
        : _statusColor(currentOrder.orderStatus);

    final statusText = currentOrder.returnStatus == 'pending'
        ? 'Chờ xác nhận hàng hoàn'
        : currentOrder.returnStatus == 'restocked'
        ? 'Đã nhận lại hàng hoàn'
        : currentOrder.returnStatus == 'discarded'
        ? 'Đã loại bỏ hàng hoàn'
        : _shippingStatusLabel(currentOrder.shippingStatus);

    return _section(
      title: 'Trạng thái đơn hàng',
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
              statusText,
              style: TextStyle(color: statusColor, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          _infoRow('Ngày đặt', _date(currentOrder.orderDate)),
          _infoRow('Vận chuyển', _shippingStatusLabel(currentOrder.shippingStatus)),
          _infoRow(
            'Ngày giao dự kiến',
            currentOrder.deliveryDate != null ? _date(currentOrder.deliveryDate!) : '',
          ),
        ],
      ),
    );
  }
}
