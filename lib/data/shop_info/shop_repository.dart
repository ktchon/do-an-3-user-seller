import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shop_app/features/customer/models/shop_info/customer_shop_model.dart';
import 'package:shop_app/features/customer/models/shop_info/shop_statistics_model.dart';

import 'package:shop_app/features/customer/models/product_model.dart';

class ShopInformationData {
  final CustomerShopModel shop;
  final ShopStatisticsModel statistics;
  final List<ProductModel> bestSellingProducts;

  const ShopInformationData({
    required this.shop,
    required this.statistics,
    required this.bestSellingProducts,
  });
}

class ShopRepository {
  ShopRepository({FirebaseFirestore? firestore}) : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _shops => _db.collection('Shops');

  CollectionReference<Map<String, dynamic>> get _users => _db.collection('Users');

  CollectionReference<Map<String, dynamic>> get _products => _db.collection('Products');

  CollectionReference<Map<String, dynamic>> get _reviews => _db.collection('Reviews');

  /// Lấy danh sách cửa hàng đang hoạt động thuộc một danh mục.
  ///
  /// Một cửa hàng có thể xuất hiện ở nhiều danh mục
  /// vì Shops.categoryIds là List<String>.
  Future<List<CustomerShopModel>> getActiveShopsByCategory(String categoryId) async {
    final normalizedCategoryId = categoryId.trim();

    if (normalizedCategoryId.isEmpty) {
      return [];
    }

    final snapshot = await _shops
        .where('categoryIds', arrayContains: normalizedCategoryId)
        .where('status', isEqualTo: 'ACTIVE')
        .get();

    return snapshot.docs.map((doc) {
      return CustomerShopModel.fromMap(doc.id, doc.data());
    }).toList();
  }

  Future<ShopInformationData> getShopInformation(String shopId) async {
    final normalizedShopId = shopId.trim();

    if (normalizedShopId.isEmpty) {
      throw ArgumentError('Shop ID không hợp lệ.');
    }

    // 1. Lấy thông tin Shop.
    final shopSnapshot = await _shops.doc(normalizedShopId).get();

    if (!shopSnapshot.exists) {
      throw StateError('Không tìm thấy cửa hàng.');
    }

    final shopData = shopSnapshot.data();

    if (shopData == null) {
      throw StateError('Dữ liệu cửa hàng không hợp lệ.');
    }

    final status = (shopData['status'] ?? '').toString().trim().toUpperCase();

    if (status != 'ACTIVE') {
      throw StateError('Cửa hàng hiện không hoạt động.');
    }

    final ownerId = (shopData['ownerId'] ?? '').toString().trim();

    if (ownerId.isEmpty) {
      throw StateError('Cửa hàng chưa có chủ sở hữu hợp lệ.');
    }

    // 2. Lấy thời gian hoạt động của Seller.
    final userSnapshot = await _users.doc(ownerId).get();

    final lastActiveAt = CustomerShopModel.parseDate(userSnapshot.data()?['lastActiveAt']);

    final shop = CustomerShopModel.fromMap(shopSnapshot.id, shopData, lastActiveAt: lastActiveAt);

    // 3. Lấy các sản phẩm thuộc Shop.
    final productSnapshot = await _products.where('shopId', isEqualTo: normalizedShopId).get();

    final visibleDocuments = productSnapshot.docs
        .where((doc) => _isVisibleToCustomer(doc.data()))
        .toList();

    final products = visibleDocuments.map(ProductModel.fromSnapshot).toList();

    // 4. Sắp xếp sản phẩm bán chạy.
    products.sort((a, b) {
      final soldCompare = b.sold.compareTo(a.sold);

      if (soldCompare != 0) return soldCompare;

      final dateA = a.createdAt ?? a.date;
      final dateB = b.createdAt ?? b.date;

      if (dateA == null || dateB == null) return 0;

      return dateB.compareTo(dateA);
    });

    final bestSellingProducts = products.take(4).toList();

    // 5. Tính rating từ toàn bộ Reviews của sản phẩm thuộc Shop.
    final reviewStatistics = await _calculateShopRating(
      products.map((product) => product.id).toList(),
    );

    // 6. Đọc tỷ lệ phản hồi nếu Shop đã có dữ liệu thống kê.
    final rawResponseRate = shopData['responseRate'] ?? shopData['chatResponseRate'];

    double? responseRate;

    if (rawResponseRate is num) {
      final value = rawResponseRate.toDouble();

      responseRate = value <= 1 ? value * 100 : value;
      responseRate = responseRate.clamp(0, 100).toDouble();
    }

    final statistics = ShopStatisticsModel(
      rating: reviewStatistics.rating,
      reviewCount: reviewStatistics.count,
      productCount: products.length,
      responseRate: responseRate,
    );

    return ShopInformationData(
      shop: shop,
      statistics: statistics,
      bestSellingProducts: bestSellingProducts,
    );
  }

  bool _isVisibleToCustomer(Map<String, dynamic> data) {
    final rawApproval = (data['approvalStatus'] ?? data['ApprovalStatus'] ?? '')
        .toString()
        .trim()
        .toUpperCase();

    if (rawApproval.isNotEmpty) {
      final active = data['isActive'] ?? data['IsActive'];

      return rawApproval == 'APPROVED' && active == true;
    }

    final rawStatus = (data['status'] ?? data['Status'] ?? '').toString().trim().toUpperCase();

    if (const {'PENDING', 'REJECTED', 'INACTIVE', 'DISABLED', 'DRAFT'}.contains(rawStatus)) {
      return false;
    }

    final active = data['isActive'] ?? data['IsActive'];

    return active != false && active != 0;
  }

  Future<_ReviewStatistics> _calculateShopRating(List<String> productIds) async {
    if (productIds.isEmpty) {
      return const _ReviewStatistics(rating: 0, count: 0);
    }

    double totalRating = 0;
    int totalReviews = 0;

    // Firestore whereIn hỗ trợ tối đa 30 phần tử mỗi truy vấn.
    for (var i = 0; i < productIds.length; i += 30) {
      final end = (i + 30 < productIds.length) ? i + 30 : productIds.length;

      final batchIds = productIds.sublist(i, end);

      final snapshot = await _reviews.where('productId', whereIn: batchIds).get();

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final rawRating = data['rating'];

        if (rawRating is! num) continue;

        final rating = rawRating.toDouble();

        // Chỉ tính điểm hợp lệ từ 1 đến 5.
        if (rating < 1 || rating > 5) continue;

        totalRating += rating;
        totalReviews++;
      }
    }

    return _ReviewStatistics(
      rating: totalReviews == 0 ? 0 : totalRating / totalReviews,
      count: totalReviews,
    );
  }
}

class _ReviewStatistics {
  final double rating;
  final int count;

  const _ReviewStatistics({required this.rating, required this.count});
}
