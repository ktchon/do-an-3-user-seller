import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:shop_app/features/customer/models/reviews/reviews_model.dart';

class SellerReviewShop {
  final String id;
  final String ownerId;
  final String name;
  final String logo;

  const SellerReviewShop({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.logo,
  });
}

class SellerReviewItem {
  final ReviewModel review;
  final String productName;
  final String productThumbnail;
  final String productDescription;
  final String productCategoryId;

  const SellerReviewItem({
    required this.review,
    required this.productName,
    required this.productThumbnail,
    required this.productDescription,
    required this.productCategoryId,
  });
}

/// Repository riêng cho nghiệp vụ Seller.
/// Không cung cấp thao tác xóa document Reviews gốc.
class SellerReviewRepository {
  SellerReviewRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _currentUserId {
    final id = _auth.currentUser?.uid;
    if (id == null || id.isEmpty) {
      throw StateError('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    }
    return id;
  }

  /// Lấy Shop đang thuộc tài khoản Seller đăng nhập.
  /// Không nhận shopId từ UI làm căn cứ xác thực.
  Future<SellerReviewShop> getOwnedActiveShop() async {
    final uid = _currentUserId;
    final snapshot = await _db.collection('Shops').where('ownerId', isEqualTo: uid).get();

    final matches = snapshot.docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString().toUpperCase();
      return status == 'ACTIVE';
    }).toList();

    if (matches.isEmpty) {
      throw StateError('Không tìm thấy cửa hàng đang hoạt động của tài khoản này.');
    }
    if (matches.length > 1) {
      throw StateError(
        'Tài khoản có nhiều Shop đang hoạt động. Cần chọn Shop hiện hành từ Seller context.',
      );
    }

    final doc = matches.single;
    final data = doc.data();
    return SellerReviewShop(
      id: doc.id,
      ownerId: uid,
      name: (data['name'] ?? 'Cửa hàng').toString(),
      logo: (data['logo'] ?? '').toString(),
    );
  }

  /// Theo dõi số đánh giá Seller chưa xem.
  /// Chỉ lấy Review có shopId tương ứng.
  /// Đánh giá cũ không có sellerViewed sẽ không được tính.
  Stream<int> watchUnreadReviewCount(String shopId) {
    return _db.collection('Reviews').where('shopId', isEqualTo: shopId).snapshots().map((snapshot) {
      return snapshot.docs.where((doc) {
        return doc.data()['sellerViewed'] == false;
      }).length;
    });
  }

  /// Đánh dấu các đánh giá chưa xem của Shop hiện tại thành đã xem.
  /// Chia batch để không vượt giới hạn 500 writes của Firestore.
  Future<void> markUnreadReviewsAsViewed(String shopId) async {
    await _assertOwnsShop(shopId);

    final snapshot = await _db.collection('Reviews').where('shopId', isEqualTo: shopId).get();

    final unreadDocs = snapshot.docs.where((doc) {
      return doc.data()['sellerViewed'] == false;
    }).toList();

    for (var i = 0; i < unreadDocs.length; i += 450) {
      final end = (i + 450 < unreadDocs.length) ? i + 450 : unreadDocs.length;

      final batch = _db.batch();

      for (final doc in unreadDocs.sublist(i, end)) {
        batch.update(doc.reference, {
          'sellerViewed': true,
          'sellerViewedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
    }
  }

  Future<void> _assertOwnsShop(String shopId) async {
    final uid = _currentUserId;
    final shopDoc = await _db.collection('Shops').doc(shopId).get();

    if (!shopDoc.exists || shopDoc.data()?['ownerId'] != uid) {
      throw StateError('Bạn không có quyền thao tác với cửa hàng này.');
    }

    final status = (shopDoc.data()?['status'] ?? '').toString().toUpperCase();
    if (status != 'ACTIVE') {
      throw StateError('Cửa hàng hiện không ở trạng thái hoạt động.');
    }
  }

  Future<List<SellerReviewItem>> getReviewsForShop(String shopId) async {
    await _assertOwnsShop(shopId);

    // Đọc Product để xác định tập productId thuộc Shop.
    // Cách này vẫn lấy được Review cũ chưa có trường shopId.
    final productsSnapshot = await _db.collection('Products').get();
    final productDataById = <String, Map<String, dynamic>>{};

    for (final doc in productsSnapshot.docs) {
      final data = doc.data();
      final productShopId = (data['shopId'] ?? data['ShopId'] ?? '').toString();
      if (productShopId == shopId) {
        productDataById[doc.id] = data;
      }
    }

    if (productDataById.isEmpty) return const [];

    final productIds = productDataById.keys.toList();
    final reviewDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    // Firestore whereIn hỗ trợ tối đa 30 phần tử trong cấu hình hiện tại.
    for (var i = 0; i < productIds.length; i += 30) {
      final end = (i + 30 < productIds.length) ? i + 30 : productIds.length;
      final batchIds = productIds.sublist(i, end);

      final snapshot = await _db.collection('Reviews').where('productId', whereIn: batchIds).get();

      reviewDocs.addAll(snapshot.docs);
    }

    final items = reviewDocs.map((doc) {
      final review = ReviewModel.fromSnapshot(doc);
      final product = productDataById[review.productId]!;
      return SellerReviewItem(
        review: review,
        productName: (product['title'] ?? product['Title'] ?? 'Sản phẩm').toString(),
        productThumbnail: (product['thumbnail'] ?? product['Thumbnail'] ?? '').toString(),
        productDescription: (product['description'] ?? product['Description'] ?? '').toString(),
        productCategoryId: (product['categoryId'] ?? product['CategoryId'] ?? '').toString(),
      );
    }).toList();

    items.sort((a, b) => b.review.createdAt.compareTo(a.review.createdAt));
    return items;
  }

  Future<void> saveReply({
    required String shopId,
    required String shopName,
    required String shopLogo,
    required String reviewId,
    required String productId,
    required String comment,
  }) async {
    final text = comment.trim();
    if (text.isEmpty) throw ArgumentError('Nội dung phản hồi không được để trống.');

    await _assertOwnsShop(shopId);
    final sellerId = _currentUserId;

    final productDoc = await _db.collection('Products').doc(productId).get();
    final product = productDoc.data();
    if (!productDoc.exists ||
        (product?['shopId'] ?? product?['ShopId'] ?? '').toString() != shopId) {
      throw StateError('Sản phẩm không thuộc cửa hàng của bạn.');
    }

    final reviewRef = _db.collection('Reviews').doc(reviewId);
    await _db.runTransaction((transaction) async {
      final reviewDoc = await transaction.get(reviewRef);
      if (!reviewDoc.exists) throw StateError('Đánh giá không còn tồn tại.');

      final review = reviewDoc.data()!;
      if ((review['productId'] ?? '').toString() != productId) {
        throw StateError('Dữ liệu đánh giá không khớp với sản phẩm.');
      }

      final existing = review['sellerReply'];
      final existingMap = existing is Map
          ? Map<String, dynamic>.from(existing)
          : <String, dynamic>{};

      if (existingMap.isNotEmpty && (existingMap['sellerId'] ?? '').toString() != sellerId) {
        throw StateError('Phản hồi hiện tại không thuộc quyền quản lý của bạn.');
      }

      transaction.update(reviewRef, {
        'shopId': shopId,
        'sellerReply': {
          'sellerId': sellerId,
          'shopId': shopId,
          'sellerName': shopName,
          'sellerAvatar': shopLogo,
          'comment': text,
          'createdAt': existingMap['createdAt'] ?? FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      });
    });
  }

  Future<void> deleteReply({required String shopId, required String reviewId}) async {
    await _assertOwnsShop(shopId);
    final sellerId = _currentUserId;
    final ref = _db.collection('Reviews').doc(reviewId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StateError('Đánh giá không còn tồn tại.');

      final rawReply = snapshot.data()?['sellerReply'];
      if (rawReply is! Map ||
          (rawReply['sellerId'] ?? '').toString() != sellerId ||
          (rawReply['shopId'] ?? '').toString() != shopId) {
        throw StateError('Bạn không có quyền xóa phản hồi này.');
      }

      // Chỉ xóa sellerReply, tuyệt đối không xóa Review document.
      transaction.update(ref, {'sellerReply': FieldValue.delete()});
    });
  }

  Future<void> reportReview({
    required String shopId,
    required String reviewId,
    required String productId,
    required String reason,
  }) async {
    final text = reason.trim();
    if (text.isEmpty) throw ArgumentError('Vui lòng chọn lý do báo cáo.');

    await _assertOwnsShop(shopId);
    final sellerId = _currentUserId;

    final productDoc = await _db.collection('Products').doc(productId).get();
    final productShopId = (productDoc.data()?['shopId'] ?? productDoc.data()?['ShopId'] ?? '')
        .toString();
    if (!productDoc.exists || productShopId != shopId) {
      throw StateError('Sản phẩm không thuộc cửa hàng của bạn.');
    }

    final reviewDoc = await _db.collection('Reviews').doc(reviewId).get();
    if (!reviewDoc.exists || (reviewDoc.data()?['productId'] ?? '').toString() != productId) {
      throw StateError('Đánh giá không hợp lệ hoặc đã bị xóa.');
    }

    // ID ổn định giúp Seller không gửi lặp báo cáo cho cùng một review.
    final reportId = 'seller_${shopId}_$reviewId';
    final reportRef = _db.collection('Reports').doc(reportId);
    final existing = await reportRef.get();
    if (existing.exists) {
      throw StateError('Cửa hàng đã báo cáo đánh giá này trước đó.');
    }

    await reportRef.set({
      'reviewId': reviewId,
      'productId': productId,
      'userId': sellerId,
      'reporterRole': 'SELLER',
      'shopId': shopId,
      'reason': text,
      'status': 'PENDING',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
