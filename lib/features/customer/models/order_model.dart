import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shop_app/features/personalization/models/address_model.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';
import 'package:shop_app/features/customer/models/order_timeline/order_timeline_model.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class OrderModel {
  final String id;
  final String userId;
  final String shopId;

  // Trạng thái xử lý đơn hàng.
  final OrderProcessingStatus orderStatus;

  // Các trạng thái độc lập.
  final ShippingStatus shippingStatus;
  final PaymentStatus paymentStatus;
  final ReturnStatus returnStatus;

  final double totalAmount;
  final double itemsSubtotal;
  final double discountAmount;

  final DateTime orderDate;
  final String paymentMethod;
  final AddressModel? address;
  final DateTime? deliveryDate;

  final String? cancelReason;
  final String? refusalReason;
  final String? deliveryFailureReason;

  final String? returnReason;
  final String? returnDescription;
  final String? returnRejectionReason;

  final List<CartItemModel> items;
  final String paymentNote;
  final DateTime? expireAt;
  final String? couponId;
  final List<OrderTimeline> timeline;

  // Giữ các trường cũ để tương thích dữ liệu QR/legacy.
  final String? ghnCode;
  final String? ghnStatus;
  final String? shippingProvider;

  OrderModel({
    required this.id,
    this.userId = '',
    this.shopId = '',
    OrderStatus? status,
    OrderProcessingStatus? orderStatus,
    ShippingStatus shippingStatus = ShippingStatus.awaitingPickup,
    PaymentStatus? paymentStatus,
    ReturnStatus returnStatus = ReturnStatus.none,
    required this.totalAmount,
    double? itemsSubtotal,
    this.discountAmount = 0,
    required this.orderDate,
    this.paymentMethod = 'COD',
    this.address,
    this.deliveryDate,
    this.cancelReason,
    this.refusalReason,
    this.deliveryFailureReason,
    this.returnReason,
    this.returnDescription,
    this.returnRejectionReason,
    required this.items,
    required this.paymentNote,
    this.expireAt,
    this.couponId,
    this.timeline = const [],
    this.ghnCode,
    this.ghnStatus,
    this.shippingProvider,
  }) : orderStatus = orderStatus ?? _fromLegacyStatus(status ?? OrderStatus.processing),
       shippingStatus = shippingStatus,
       paymentStatus = paymentStatus ?? _paymentStatusFromLegacy(status),
       returnStatus = returnStatus,
       itemsSubtotal = itemsSubtotal ?? totalAmount;

  /// API tương thích với các màn hình đang sử dụng order.status.
  ///
  /// Ưu tiên trạng thái vận chuyển vì đây là trạng thái khách hàng
  /// thường quan tâm khi theo dõi đơn hàng.
  OrderStatus get status {
    if (shippingStatus == ShippingStatus.delivered) {
      return OrderStatus.delivered;
    }

    if (shippingStatus == ShippingStatus.pickedUp ||
        shippingStatus == ShippingStatus.inTransit ||
        shippingStatus == ShippingStatus.outForDelivery ||
        shippingStatus == ShippingStatus.returning ||
        shippingStatus == ShippingStatus.returned) {
      return OrderStatus.shipped;
    }

    if (paymentStatus == PaymentStatus.paid) {
      return OrderStatus.paid;
    }

    switch (orderStatus) {
      case OrderProcessingStatus.pending:
        return OrderStatus.pending;
      case OrderProcessingStatus.confirmed:
        return OrderStatus.confirmed;
      case OrderProcessingStatus.processing:
      case OrderProcessingStatus.readyForPickup:
        return OrderStatus.processing;
      case OrderProcessingStatus.cancelled:
        return OrderStatus.cancelled;
      case OrderProcessingStatus.completed:
        return OrderStatus.delivered;
    }
  }

  String get formattedOrderDate => THelperFunctions.getFormattedDate(orderDate);

  String get formattedDeliveryDate =>
      deliveryDate != null ? THelperFunctions.getFormattedDate(deliveryDate!) : '';

  String get orderStatusText {
    if (shippingStatus == ShippingStatus.customerRefused) {
      return 'Customer refused delivery';
    }

    if (shippingStatus == ShippingStatus.deliveryFailed) {
      return 'Delivery failed';
    }

    if (shippingStatus == ShippingStatus.returning) {
      return 'Returning to shop';
    }

    if (shippingStatus == ShippingStatus.returned) {
      return 'Returned to shop';
    }

    if (shippingStatus == ShippingStatus.delivered) {
      return 'Delivered';
    }

    if (shippingStatus == ShippingStatus.outForDelivery) {
      return 'Out for delivery';
    }

    if (shippingStatus == ShippingStatus.inTransit || shippingStatus == ShippingStatus.pickedUp) {
      return 'Shipment on the way';
    }

    switch (orderStatus) {
      case OrderProcessingStatus.pending:
        return 'Pending';
      case OrderProcessingStatus.confirmed:
        return 'Confirmed';
      case OrderProcessingStatus.processing:
        return 'Processing';
      case OrderProcessingStatus.readyForPickup:
        return 'Ready for pickup';
      case OrderProcessingStatus.cancelled:
        return 'Cancelled';
      case OrderProcessingStatus.completed:
        return 'Completed';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'shopId': shopId,
      'orderStatus': orderStatus.name,
      'shippingStatus': shippingStatus.name,
      'paymentStatus': paymentStatus.name,
      'returnStatus': returnStatus.name,

      // Trường status chỉ phục vụ tương thích với code cũ.
      'status': status.name,

      'totalAmount': totalAmount,
      'itemsSubtotal': itemsSubtotal,
      'discountAmount': discountAmount,
      'orderDate': Timestamp.fromDate(orderDate),
      'paymentMethod': paymentMethod,
      'paymentNote': paymentNote,
      'address': address?.toJson(),
      'deliveryDate': deliveryDate != null ? Timestamp.fromDate(deliveryDate!) : null,
      'cancelReason': cancelReason,
      'refusalReason': refusalReason,
      'deliveryFailureReason': deliveryFailureReason,
      'returnReason': returnReason,
      'returnDescription': returnDescription,
      'returnRejectionReason': returnRejectionReason,
      'items': items.map((item) => item.toJson()).toList(),
      'expireAt': expireAt != null ? Timestamp.fromDate(expireAt!) : null,
      'couponId': couponId,
      'timeline': timeline.map((item) => item.toJson()).toList(),
      'ghnCode': ghnCode,
      'ghnStatus': ghnStatus,
      'shippingProvider': shippingProvider,
    };
  }

  factory OrderModel.fromSnapshot(DocumentSnapshot snapshot) {
    final data = snapshot.data() as Map<String, dynamic>? ?? {};

    return OrderModel.fromMap(snapshot.id, data);
  }

  factory OrderModel.fromMap(String documentId, Map<String, dynamic> data) {
    final legacyStatus = _parseLegacyStatus(data['status']);

    return OrderModel(
      id: documentId,
      userId: data['userId']?.toString() ?? '',
      shopId: data['shopId']?.toString() ?? '',
      status: legacyStatus,
      orderStatus: _parseEnum(
        OrderProcessingStatus.values,
        data['orderStatus'],
        fallback: _fromLegacyStatus(legacyStatus ?? OrderStatus.processing),
      ),
      shippingStatus: _parseEnum(
        ShippingStatus.values,
        data['shippingStatus'],
        fallback: _shippingStatusFromLegacy(legacyStatus),
      ),
      paymentStatus: _parseEnum(
        PaymentStatus.values,
        data['paymentStatus'],
        fallback: _paymentStatusFromLegacy(legacyStatus),
      ),
      returnStatus: _parseEnum(
        ReturnStatus.values,
        data['returnStatus'],
        fallback: ReturnStatus.none,
      ),
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0,
      itemsSubtotal:
          (data['itemsSubtotal'] as num?)?.toDouble() ??
          (data['totalAmount'] as num?)?.toDouble() ??
          0,
      discountAmount: (data['discountAmount'] as num?)?.toDouble() ?? 0,
      orderDate: _dateFromValue(data['orderDate']) ?? DateTime.now(),
      paymentMethod: data['paymentMethod']?.toString() ?? 'COD',
      paymentNote: data['paymentNote']?.toString() ?? '',
      address: data['address'] is Map
          ? AddressModel.fromMap(Map<String, dynamic>.from(data['address'] as Map))
          : null,
      deliveryDate: _dateFromValue(data['deliveryDate']),
      cancelReason: data['cancelReason']?.toString(),
      refusalReason: data['refusalReason']?.toString(),
      deliveryFailureReason: data['deliveryFailureReason']?.toString(),
      returnReason: data['returnReason']?.toString(),
      returnDescription: data['returnDescription']?.toString(),
      returnRejectionReason: data['returnRejectionReason']?.toString(),
      items:
          (data['items'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((item) => CartItemModel.fromJson(Map<String, dynamic>.from(item)))
              .toList() ??
          [],
      expireAt: _dateFromValue(data['expireAt']),
      couponId: data['couponId']?.toString(),
      timeline:
          (data['timeline'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((item) => OrderTimeline.fromMap(Map<String, dynamic>.from(item)))
              .toList() ??
          [],
      ghnCode: data['ghnCode']?.toString(),
      ghnStatus: data['ghnStatus']?.toString(),
      shippingProvider: data['shippingProvider']?.toString(),
    );
  }

  OrderModel copyWith({
    OrderStatus? status,
    OrderProcessingStatus? orderStatus,
    ShippingStatus? shippingStatus,
    PaymentStatus? paymentStatus,
    ReturnStatus? returnStatus,
    String? cancelReason,
    String? refusalReason,
    String? deliveryFailureReason,
    String? returnReason,
    String? returnDescription,
    String? returnRejectionReason,
    double? totalAmount,
    double? itemsSubtotal,
    double? discountAmount,
    DateTime? deliveryDate,
    DateTime? expireAt,
    List<OrderTimeline>? timeline,
    String? ghnCode,
    String? ghnStatus,
    String? shippingProvider,
  }) {
    return OrderModel(
      id: id,
      userId: userId,
      shopId: shopId,
      status: status ?? this.status,
      orderStatus: orderStatus ?? (status != null ? _fromLegacyStatus(status) : this.orderStatus),
      shippingStatus:
          shippingStatus ??
          (status != null ? _shippingStatusFromLegacy(status) : this.shippingStatus),
      paymentStatus:
          paymentStatus ?? (status != null ? _paymentStatusFromLegacy(status) : this.paymentStatus),
      returnStatus: returnStatus ?? this.returnStatus,
      totalAmount: totalAmount ?? this.totalAmount,
      itemsSubtotal: itemsSubtotal ?? this.itemsSubtotal,
      discountAmount: discountAmount ?? this.discountAmount,
      orderDate: orderDate,
      paymentMethod: paymentMethod,
      address: address,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      cancelReason: cancelReason ?? this.cancelReason,
      refusalReason: refusalReason ?? this.refusalReason,
      deliveryFailureReason: deliveryFailureReason ?? this.deliveryFailureReason,
      returnReason: returnReason ?? this.returnReason,
      returnDescription: returnDescription ?? this.returnDescription,
      returnRejectionReason: returnRejectionReason ?? this.returnRejectionReason,
      items: items,
      paymentNote: paymentNote,
      expireAt: expireAt ?? this.expireAt,
      couponId: couponId,
      timeline: timeline ?? this.timeline,
      ghnCode: ghnCode ?? this.ghnCode,
      ghnStatus: ghnStatus ?? this.ghnStatus,
      shippingProvider: shippingProvider ?? this.shippingProvider,
    );
  }

  static OrderProcessingStatus _fromLegacyStatus(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return OrderProcessingStatus.pending;
      case OrderStatus.confirmed:
        return OrderProcessingStatus.confirmed;
      case OrderStatus.cancelled:
        return OrderProcessingStatus.cancelled;
      case OrderStatus.processing:
      case OrderStatus.shipped:
      case OrderStatus.delivered:
      case OrderStatus.paid:
        return OrderProcessingStatus.processing;
    }
  }

  static PaymentStatus _paymentStatusFromLegacy(OrderStatus? status) {
    return status == OrderStatus.paid ? PaymentStatus.paid : PaymentStatus.unpaid;
  }

  static ShippingStatus _shippingStatusFromLegacy(OrderStatus? status) {
    switch (status) {
      case OrderStatus.shipped:
        return ShippingStatus.inTransit;
      case OrderStatus.delivered:
        return ShippingStatus.delivered;
      default:
        return ShippingStatus.awaitingPickup;
    }
  }

  static OrderStatus? _parseLegacyStatus(dynamic value) {
    if (value == null) return null;

    final normalized = value.toString().trim().toLowerCase();

    for (final status in OrderStatus.values) {
      if (status.name.toLowerCase() == normalized) {
        return status;
      }
    }

    return null;
  }

  static T _parseEnum<T extends Enum>(List<T> values, dynamic rawValue, {required T fallback}) {
    if (rawValue == null) return fallback;

    final normalized = rawValue
        .toString()
        .trim()
        .toLowerCase()
        .replaceAll('_', '')
        .replaceAll('-', '')
        .replaceAll(' ', '');

    for (final value in values) {
      if (value.name.toLowerCase() == normalized) {
        return value;
      }
    }

    return fallback;
  }

  static DateTime? _dateFromValue(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return null;
  }
}
