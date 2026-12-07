import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:shop_app/data/follow/repositories/shop_follow_repository.dart';
import 'package:shop_app/data/shop_info/shop_repository.dart';
import 'package:shop_app/features/seller/models/seller_product_model.dart';
import 'package:shop_app/features/seller/repositories/seller_product_repository.dart';

class SellerDashboardRevenuePoint {
  const SellerDashboardRevenuePoint({required this.label, required this.amount});

  final String label;
  final double amount;
}

class SellerDashboardData {
  const SellerDashboardData({
    required this.shopId,
    required this.shopName,
    required this.revenue,
    required this.orderCount,
    required this.cancelledOrderCount,
    required this.activeProductCount,
    required this.followerCount,
    required this.shopRating,
    required this.reviewCount,
    required this.revenuePoints,
    required this.bestSellingProducts,
    required this.lowStockProducts,
  });

  final String shopId;
  final String shopName;
  final double revenue;
  final int orderCount;
  final int cancelledOrderCount;
  final int activeProductCount;
  final int followerCount;
  final double shopRating;
  final int reviewCount;
  final List<SellerDashboardRevenuePoint> revenuePoints;
  final List<SellerProductModel> bestSellingProducts;
  final List<SellerProductModel> lowStockProducts;
}

class SellerDashboardRepository {
  SellerDashboardRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    SellerProductRepository? productRepository,
    ShopRepository? shopRepository,
    ShopFollowRepository? followRepository,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _productRepository =
           productRepository ?? SellerProductRepository(firestore: firestore, auth: auth),
       _shopRepository = shopRepository ?? ShopRepository(firestore: firestore),
       _followRepository =
           followRepository ?? ShopFollowRepository(firestore: firestore, auth: auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final SellerProductRepository _productRepository;
  final ShopRepository _shopRepository;
  final ShopFollowRepository _followRepository;

  static const int lowStockThreshold = 5;
  static const int productListLimit = 5;

  Future<SellerDashboardData> loadDashboard({
    required int rangeDays,
    required String grouping,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Bạn cần đăng nhập để xem Dashboard.');
    }

    final shopSnapshot = await _db
        .collection('Shops')
        .where('ownerId', isEqualTo: user.uid)
        .where('status', isEqualTo: 'ACTIVE')
        .limit(2)
        .get();

    if (shopSnapshot.docs.isEmpty) {
      throw StateError('Không tìm thấy cửa hàng đang hoạt động của tài khoản này.');
    }

    if (shopSnapshot.docs.length > 1) {
      throw StateError(
        'Tài khoản đang có nhiều cửa hàng hoạt động. '
        'Cần chọn shop trước khi hiển thị Dashboard.',
      );
    }

    final shopDoc = shopSnapshot.docs.first;
    final shopId = shopDoc.id;
    final shopName = (shopDoc.data()['name'] ?? 'Cửa hàng').toString();

    final now = DateTime.now();
    final rangeStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: rangeDays - 1));

    // Tái sử dụng luồng lấy sản phẩm hiện có của Seller.
    final allProducts = await _productRepository.getProductsStream(shopId).first;
    final activeProducts = allProducts.where(_isVisibleProduct).toList();

    // Tái sử dụng cách tính rating Shop hiện có:
    // trung bình trên toàn bộ review hợp lệ của tất cả sản phẩm thuộc Shop.
    final shopInformation = await _shopRepository.getShopInformation(shopId);

    // Tái sử dụng bộ đếm follower đã loại trừ document của chủ Shop.
    final followerCount = await _followRepository.watchFollowerCount(shopId).first;

    final orderSnapshot = await _db.collection('Orders').where('shopId', isEqualTo: shopId).get();

    final orders = orderSnapshot.docs.map((doc) => doc.data()).toList();

    var orderCount = 0;
    var cancelledOrderCount = 0;
    var revenue = 0.0;

    for (final order in orders) {
      final createdAt = _dateValue(order['createdAt']) ?? _dateValue(order['orderDate']);

      // Chỉ đếm đơn được tạo trong khoảng thời gian Dashboard.
      if (createdAt != null && !createdAt.isBefore(rangeStart) && !createdAt.isAfter(now)) {
        orderCount++;

        // Đếm riêng đơn đã hủy.
        final orderStatus = (order['orderStatus'] ?? order['status'] ?? 'pending')
            .toString()
            .trim()
            .toLowerCase();

        if (orderStatus == 'cancelled') {
          cancelledOrderCount++;
        }
      }

      final shippingStatus = (order['shippingStatus'] ?? '').toString().trim().toLowerCase();

      // Chỉ đơn đã giao thành công mới được tính doanh thu.
      if (shippingStatus != 'delivered') continue;

      final deliveredAt = _dateValue(order['deliveredAt']);
      if (deliveredAt == null || deliveredAt.isBefore(rangeStart) || deliveredAt.isAfter(now)) {
        continue;
      }

      final itemsSubtotal = _numberValue(order['itemsSubtotal']);
      final discountAmount = _numberValue(order['discountAmount']);

      final netRevenue = itemsSubtotal - discountAmount;
      revenue += netRevenue > 0 ? netRevenue : 0;
    }

    final revenuePoints = _buildRevenuePoints(
      orders: orders,
      start: rangeStart,
      end: now,
      grouping: grouping,
    );

    final bestSellingProducts = activeProducts.where((product) => product.sold > 0).toList()
      ..sort((a, b) => b.sold.compareTo(a.sold));

    final lowStockProducts =
        activeProducts.where((product) => product.stock <= lowStockThreshold).toList()
          ..sort((a, b) => a.stock.compareTo(b.stock));

    return SellerDashboardData(
      shopId: shopId,
      shopName: shopName,
      revenue: revenue,
      orderCount: orderCount,
      cancelledOrderCount: cancelledOrderCount,
      activeProductCount: activeProducts.length,
      followerCount: followerCount,
      shopRating: shopInformation.statistics.rating,
      reviewCount: shopInformation.statistics.reviewCount,
      revenuePoints: revenuePoints,
      bestSellingProducts: bestSellingProducts.take(productListLimit).toList(),
      lowStockProducts: lowStockProducts.take(productListLimit).toList(),
    );
  }

  bool _isVisibleProduct(SellerProductModel product) {
    return product.approvalStatus.trim().toUpperCase() == 'APPROVED' && product.isActive;
  }

  List<SellerDashboardRevenuePoint> _buildRevenuePoints({
    required List<Map<String, dynamic>> orders,
    required DateTime start,
    required DateTime end,
    required String grouping,
  }) {
    final buckets = <DateTime, double>{};

    DateTime bucketStart(DateTime date) {
      final day = DateTime(date.year, date.month, date.day);
      switch (grouping) {
        case 'week':
          return day.subtract(Duration(days: day.weekday - 1));
        case 'month':
          return DateTime(date.year, date.month);
        default:
          return day;
      }
    }

    DateTime cursor = bucketStart(start);
    final lastBucket = bucketStart(end);

    while (!cursor.isAfter(lastBucket)) {
      buckets[cursor] = 0;
      if (grouping == 'week') {
        cursor = cursor.add(const Duration(days: 7));
      } else if (grouping == 'month') {
        cursor = DateTime(cursor.year, cursor.month + 1);
      } else {
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    for (final order in orders) {
      if ((order['shippingStatus'] ?? '').toString().trim().toLowerCase() != 'delivered') {
        continue;
      }

      final deliveredAt = _dateValue(order['deliveredAt']);
      if (deliveredAt == null || deliveredAt.isBefore(start) || deliveredAt.isAfter(end)) {
        continue;
      }

      final key = bucketStart(deliveredAt);
      if (!buckets.containsKey(key)) continue;

      final netRevenue =
          _numberValue(order['itemsSubtotal']) - _numberValue(order['discountAmount']);
      final amount = netRevenue > 0 ? netRevenue : 0.0;

      buckets[key] = (buckets[key] ?? 0) + amount;
    }

    return buckets.entries.map((entry) {
      final date = entry.key;
      final label = grouping == 'month'
          ? '${date.month}/${date.year}'
          : grouping == 'week'
          ? '${date.day}/${date.month}'
          : '${date.day}/${date.month}';

      return SellerDashboardRevenuePoint(label: label, amount: entry.value);
    }).toList();
  }

  DateTime? _dateValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  double _numberValue(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
