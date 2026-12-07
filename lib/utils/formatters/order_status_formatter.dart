import 'package:flutter/material.dart';
import 'package:shop_app/features/customer/models/order_model.dart';

class OrderStatusFormatter {
  OrderStatusFormatter._();

  static String _value(dynamic value) {
    return value.toString().split('.').last.trim();
  }

  // ============================================================
  // ORDER PROCESSING
  // ============================================================

  static String orderProcessing(OrderModel order) {
    switch (_value(order.orderStatus)) {
      case 'pending':
        return 'Chờ xác nhận';
      case 'confirmed':
        return 'Đã xác nhận';
      case 'processing':
        return 'Đang chuẩn bị hàng';
      case 'readyForPickup':
        return 'Chờ đơn vị vận chuyển lấy hàng';
      case 'cancelled':
        return 'Đã hủy';
      case 'completed':
        return 'Hoàn tất';
      default:
        return 'Không xác định';
    }
  }

  // ============================================================
  // SHIPPING
  // ============================================================

  static String shipping(OrderModel order) {
    switch (_value(order.shippingStatus)) {
      case 'awaitingPickup':
        return 'Chờ lấy hàng';
      case 'pickedUp':
        return 'Đơn vị vận chuyển đã lấy hàng';
      case 'inTransit':
        return 'Đang vận chuyển';
      case 'outForDelivery':
        return 'Đang giao hàng';
      case 'delivered':
        return 'Đã giao hàng';
      case 'deliveryFailed':
        return 'Giao hàng thất bại';
      case 'customerRefused':
        return 'Khách từ chối nhận hàng';
      case 'returning':
        return 'Đang hoàn hàng về cửa hàng';
      case 'returned':
        return 'Đã hoàn hàng về cửa hàng';
      default:
        return 'Không xác định';
    }
  }

  // ============================================================
  // PAYMENT
  // ============================================================

  static String payment(OrderModel order) {
    switch (_value(order.paymentStatus)) {
      case 'unpaid':
        return 'Chưa thanh toán';
      case 'pending':
        return 'Đang chờ thanh toán';
      case 'paid':
        return 'Đã thanh toán';
      case 'failed':
        return 'Thanh toán thất bại';
      case 'refundPending':
        return 'Đang chờ hoàn tiền';
      case 'refunded':
        return 'Đã hoàn tiền';
      default:
        return 'Không xác định';
    }
  }

  // ============================================================
  // RETURN
  // ============================================================

  static String returned(OrderModel order) {
    switch (_value(order.returnStatus)) {
      case 'none':
        return 'Không có yêu cầu hoàn hàng';
      case 'pending':
        return 'Chờ cửa hàng xử lý hàng hoàn';
      case 'restocked':
        return 'Đã nhập lại kho';
      case 'discarded':
        return 'Đã xác nhận không nhập lại kho';
      default:
        return 'Không xác định';
    }
  }

  // ============================================================
  // MAIN STATUS - ORDER LIST
  // ============================================================

  static String displayStatus(OrderModel order) {
    final processing = _value(order.orderStatus);
    final shippingStatus = _value(order.shippingStatus);
    final returnStatus = _value(order.returnStatus);

    if (processing == 'cancelled') {
      return 'Đã hủy';
    }

    if (shippingStatus == 'customerRefused') {
      return 'Khách từ chối nhận hàng';
    }

    if (shippingStatus == 'deliveryFailed') {
      return 'Giao hàng thất bại';
    }

    if (shippingStatus == 'returning') {
      return 'Đang hoàn hàng về cửa hàng';
    }

    if (returnStatus == 'pending') {
      return 'Chờ xử lý hàng hoàn';
    }

    if (returnStatus == 'restocked') {
      return 'Đã nhập lại kho';
    }

    if (returnStatus == 'discarded') {
      return 'Đã loại bỏ hàng hoàn';
    }

    return shipping(order);
  }

  // ============================================================
  // STATUS COLOR
  // ============================================================

  static Color statusColor(OrderModel order) {
    final processing = _value(order.orderStatus);
    final shippingStatus = _value(order.shippingStatus);
    final returnStatus = _value(order.returnStatus);

    if (processing == 'cancelled') {
      return Colors.red;
    }

    if (returnStatus == 'pending') {
      return Colors.orange;
    }

    if (returnStatus == 'restocked') {
      return Colors.green;
    }

    if (returnStatus == 'discarded') {
      return Colors.grey;
    }

    switch (shippingStatus) {
      case 'customerRefused':
      case 'deliveryFailed':
        return Colors.red;
      case 'returning':
        return Colors.deepOrange;
      case 'returned':
        return Colors.blue;
      case 'delivered':
        return Colors.green;
      case 'outForDelivery':
        return Colors.deepPurple;
      case 'inTransit':
      case 'pickedUp':
        return Colors.blue;
      case 'awaitingPickup':
        return Colors.orange;
    }

    switch (processing) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.green;
      case 'processing':
        return Colors.deepPurple;
      case 'readyForPickup':
        return Colors.blue;
      case 'cancelled':
        return Colors.red;
      case 'completed':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static bool isDelivered(OrderModel order) {
    return _value(order.shippingStatus) == 'delivered' || _value(order.orderStatus) == 'completed';
  }

  static bool isCancelled(OrderModel order) {
    return _value(order.orderStatus) == 'cancelled';
  }

  static bool canReorder(OrderModel order) {
    return isDelivered(order) || isCancelled(order);
  }
}
