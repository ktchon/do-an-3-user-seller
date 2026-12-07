import 'package:cloud_firestore/cloud_firestore.dart';

class ShipperOrderItem {
  final String productId;
  final String title;
  final String image;
  final String sku;
  final int quantity;
  final double price;
  final String variationId;
  final Map<String, dynamic> selectedVariation;

  const ShipperOrderItem({
    required this.productId,
    required this.title,
    required this.image,
    required this.sku,
    required this.quantity,
    required this.price,
    required this.variationId,
    required this.selectedVariation,
  });

  factory ShipperOrderItem.fromMap(Map<String, dynamic> data) {
    final variation = data['selectedVariation'];

    return ShipperOrderItem(
      productId: (data['productId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      image: (data['image'] ?? '').toString(),
      sku: (data['sku'] ?? '').toString(),
      quantity: (data['quantity'] as num?)?.toInt() ?? 0,
      price: (data['price'] as num?)?.toDouble() ?? 0,
      variationId: (data['variationId'] ?? '').toString(),
      selectedVariation: variation is Map ? Map<String, dynamic>.from(variation) : {},
    );
  }
}

class ShipperOrderModel {
  final String id;
  final String userId;
  final String shopId;

  final String orderStatus;
  final String shippingStatus;
  final String paymentStatus;
  final String paymentMethod;

  final double totalAmount;
  final double itemsSubtotal;

  final List<ShipperOrderItem> items;
  final Map<String, dynamic>? address;
  final List<Map<String, dynamic>> timeline;

  final String? deliveryFailureReason;
  final String? customerRefusalReason;

  final DateTime orderDate;
  final DateTime? deliveryDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ShipperOrderModel({
    required this.id,
    required this.userId,
    required this.shopId,
    required this.orderStatus,
    required this.shippingStatus,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.totalAmount,
    required this.itemsSubtotal,
    required this.items,
    required this.address,
    required this.timeline,
    required this.orderDate,
    this.deliveryDate,
    this.deliveryFailureReason,
    this.customerRefusalReason,
    this.createdAt,
    this.updatedAt,
  });

  factory ShipperOrderModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};

    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      return DateTime.tryParse(value?.toString() ?? '');
    }

    final rawItems = data['items'];
    final rawAddress = data['address'];
    final rawTimeline = data['timeline'];

    return ShipperOrderModel(
      id: snapshot.id,
      userId: (data['userId'] ?? '').toString(),
      shopId: (data['shopId'] ?? '').toString(),

      orderStatus: (data['orderStatus'] ?? data['status'] ?? 'pending').toString().trim(),

      shippingStatus: (data['shippingStatus'] ?? 'awaitingPickup').toString().trim(),

      paymentStatus: (data['paymentStatus'] ?? 'unpaid').toString().trim().toLowerCase(),

      paymentMethod: (data['paymentMethod'] ?? 'COD').toString(),

      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0,
      itemsSubtotal: (data['itemsSubtotal'] as num?)?.toDouble() ?? 0,

      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map((item) => ShipperOrderItem.fromMap(Map<String, dynamic>.from(item)))
                .toList()
          : [],

      address: rawAddress is Map ? Map<String, dynamic>.from(rawAddress) : null,

      timeline: rawTimeline is List
          ? rawTimeline.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
          : [],

      orderDate: parseDate(data['orderDate']) ?? parseDate(data['createdAt']) ?? DateTime.now(),

      deliveryDate: parseDate(data['deliveryDate']),
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),

      deliveryFailureReason: data['deliveryFailureReason']?.toString(),
      customerRefusalReason: data['customerRefusalReason']?.toString(),
    );
  }

  int get itemCount {
    return items.fold<int>(0, (total, item) => total + item.quantity);
  }

  String get formattedOrderId => id;

  String get recipientName {
    return (address?['Name'] ?? address?['name'] ?? address?['FullName'] ?? '').toString();
  }

  String get recipientPhone {
    return (address?['PhoneNumber'] ?? address?['phoneNumber'] ?? address?['Phone'] ?? '')
        .toString();
  }

  String get recipientAddress {
    if (address == null) return '';

    final parts = [
      address!['Street'] ?? address!['street'],
      address!['City'] ?? address!['city'],
      address!['State'] ?? address!['state'],
      address!['Country'] ?? address!['country'],
    ];

    return parts.where((part) => part != null && part.toString().trim().isNotEmpty).join(', ');
  }

  bool get isCod => paymentMethod.trim().toUpperCase() == 'COD';

  bool get isPaid => paymentStatus == 'paid';
}
