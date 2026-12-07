import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';

class SellerOrderModel {
  final String id;
  final String orderId;
  final String userId;
  final String shopId;

  /// Trạng thái xử lý do Seller quản lý.
  final String orderStatus;

  /// Trạng thái vận chuyển do Shipper quản lý.
  final String shippingStatus;

  final String paymentStatus;
  final List<CartItemModel> items;
  final double itemsSubtotal;
  final double discountAmount;
  final double totalAmount;
  final String paymentMethod;
  final String paymentNote;
  final Map<String, dynamic>? address;
  final DateTime orderDate;
  final DateTime? deliveryDate;
  final List<Map<String, dynamic>> timeline;
  final String? cancelReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Trạng thái xử lý hàng hoàn:
  /// none      : Chưa phát sinh hàng hoàn.
  /// pending   : Shipper đã bàn giao, chờ Seller quyết định.
  /// restocked : Seller đã nhận lại hàng vào kho.
  /// discarded : Seller đã xác nhận loại bỏ hàng.
  final String returnStatus;

  const SellerOrderModel({
    required this.id,
    required this.orderId,
    required this.userId,
    required this.shopId,
    required this.orderStatus,
    required this.shippingStatus,
    required this.paymentStatus,
    required this.items,
    required this.itemsSubtotal,
    this.discountAmount = 0,
    this.totalAmount = 0,
    required this.paymentMethod,
    required this.paymentNote,
    this.address,
    required this.orderDate,
    this.deliveryDate,
    this.timeline = const [],
    this.cancelReason,
    this.createdAt,
    this.updatedAt,
    this.returnStatus = 'none',
  });

  /// Giữ getter status để hạn chế ảnh hưởng tới những nơi
  /// khác trong Seller UI đang sử dụng order.status.
  String get status => orderStatus;

  factory SellerOrderModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    return SellerOrderModel.fromMap(snapshot.id, snapshot.data() ?? {});
  }

  factory SellerOrderModel.fromMap(String id, Map<String, dynamic> data) {
    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      return DateTime.tryParse(value?.toString() ?? '');
    }

    final rawItems = data['items'];
    final rawAddress = data['address'];
    final rawTimeline = data['timeline'];

    return SellerOrderModel(
      id: id,
      orderId: (data['orderId'] ?? data['id'] ?? id).toString(),
      userId: (data['userId'] ?? '').toString(),
      shopId: (data['shopId'] ?? '').toString(),

      // Dữ liệu mới ưu tiên orderStatus.
      // Fallback status dành cho đơn hàng cũ.
      orderStatus: (data['orderStatus'] ?? data['status'] ?? 'pending').toString().trim(),

      shippingStatus: (data['shippingStatus'] ?? 'awaitingPickup').toString(),

      paymentStatus: (data['paymentStatus'] ?? 'unpaid').toString().toLowerCase(),

      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map((item) => CartItemModel.fromJson(Map<String, dynamic>.from(item)))
                .toList()
          : [],

      itemsSubtotal: (data['itemsSubtotal'] as num?)?.toDouble() ?? 0,
      discountAmount: (data['discountAmount'] as num?)?.toDouble() ?? 0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0,

      paymentMethod: (data['paymentMethod'] ?? 'COD').toString(),
      paymentNote: (data['paymentNote'] ?? '').toString(),

      address: rawAddress is Map ? Map<String, dynamic>.from(rawAddress) : null,

      orderDate: parseDate(data['orderDate']) ?? parseDate(data['createdAt']) ?? DateTime.now(),

      deliveryDate: parseDate(data['deliveryDate']),

      timeline: rawTimeline is List
          ? rawTimeline.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
          : [],

      cancelReason: data['cancelReason']?.toString(),
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),
      returnStatus: (data['returnStatus'] ?? 'none').toString().trim(),
    );
  }

  int get itemCount {
    return items.fold<int>(0, (total, item) => total + item.quantity);
  }

  bool get canConfirm => orderStatus == 'pending';

  bool get canPrepare => orderStatus == 'confirmed';

  bool get canReadyForPickup => orderStatus == 'processing';

  bool get canCancel {
    return const ['pending', 'confirmed', 'processing'].contains(orderStatus);
  }

  String get formattedOrderId {
    return orderId.isNotEmpty ? orderId : id;
  }

  bool get isReturnPending => shippingStatus == 'returned' && returnStatus == 'pending';
}
