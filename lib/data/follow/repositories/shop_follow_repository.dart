import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ShopFollowPage {
  const ShopFollowPage({
    required this.documents,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> documents;
  final QueryDocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

class ShopFollowRepository {
  ShopFollowRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const int defaultPageSize = 20;

  CollectionReference<Map<String, dynamic>> get _shops => _db.collection('Shops');

  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Vui lòng đăng nhập để tiếp tục.');
    }

    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> _shopRef(String shopId) {
    final id = shopId.trim();

    if (id.isEmpty) {
      throw ArgumentError('shopId không được để trống.');
    }

    return _shops.doc(id);
  }

  CollectionReference<Map<String, dynamic>> _followers(String shopId) {
    return _shopRef(shopId).collection('Followers');
  }

  DocumentReference<Map<String, dynamic>> _followerRef({
    required String shopId,
    required String customerId,
  }) {
    return _followers(shopId).doc(customerId);
  }

  // ============================================================
  // FOLLOW SHOP
  // ============================================================

  /// Customer theo dõi Shop.
  /// Document ID = UID của Customer.
  /// UID truyền vào phải trùng UID đang đăng nhập.
  Future<void> followShop({required String shopId, required String customerId}) async {
    final currentUserId = _currentUserId;
    final normalizedShopId = shopId.trim();
    final normalizedCustomerId = customerId.trim();

    if (normalizedShopId.isEmpty || normalizedCustomerId.isEmpty) {
      throw ArgumentError('shopId và customerId không được để trống.');
    }

    if (normalizedCustomerId != currentUserId) {
      throw StateError('Thông tin tài khoản không hợp lệ.');
    }

    final shopRef = _shopRef(normalizedShopId);
    final followerRef = _followerRef(shopId: normalizedShopId, customerId: currentUserId);

    await _db.runTransaction((transaction) async {
      final shopSnapshot = await transaction.get(shopRef);

      if (!shopSnapshot.exists) {
        throw StateError('Không tìm thấy cửa hàng.');
      }

      final shopData = shopSnapshot.data() ?? {};
      final ownerId = (shopData['ownerId'] ?? '').toString().trim();
      final status = (shopData['status'] ?? '').toString().trim().toUpperCase();

      if (ownerId == currentUserId) {
        throw StateError('Bạn không thể theo dõi cửa hàng của chính mình.');
      }

      if (status != 'ACTIVE') {
        throw StateError('Cửa hàng hiện không hoạt động.');
      }

      final followerSnapshot = await transaction.get(followerRef);

      // Đã theo dõi thì không ghi lại hoặc thay đổi thời gian.
      if (followerSnapshot.exists) return;

      final now = FieldValue.serverTimestamp();

      transaction.set(followerRef, {
        'customerId': currentUserId,
        'userId': currentUserId,
        'shopId': normalizedShopId,
        'createdAt': now,
        'followedAt': now,
      });
    });
  }

  // ============================================================
  // UNFOLLOW SHOP
  // ============================================================

  /// Customer tự bỏ theo dõi Shop.
  Future<void> unfollowShop(String shopId) async {
    final customerId = _currentUserId;

    await _followerRef(shopId: shopId, customerId: customerId).delete();
  }

  // ============================================================
  // REMOVE FOLLOWER
  // ============================================================

  /// Seller xóa Customer khỏi danh sách người theo dõi Shop.
  /// Chỉ owner của Shop mới có quyền thực hiện.
  Future<void> removeFollower({required String shopId, required String customerId}) async {
    final sellerId = _currentUserId;
    final normalizedCustomerId = customerId.trim();

    if (normalizedCustomerId.isEmpty) {
      throw ArgumentError('customerId không được để trống.');
    }

    final shopRef = _shopRef(shopId);
    final followerRef = _followerRef(shopId: shopId, customerId: normalizedCustomerId);

    await _db.runTransaction((transaction) async {
      final shopSnapshot = await transaction.get(shopRef);

      if (!shopSnapshot.exists) {
        throw StateError('Cửa hàng không tồn tại.');
      }

      final ownerId = (shopSnapshot.data()?['ownerId'] ?? '').toString().trim();

      if (ownerId != sellerId) {
        throw StateError('Bạn không có quyền quản lý người theo dõi Shop này.');
      }

      final followerSnapshot = await transaction.get(followerRef);

      if (followerSnapshot.exists) {
        transaction.delete(followerRef);
      }
    });
  }

  // ============================================================
  // CHECK FOLLOW STATUS
  // ============================================================

  /// Realtime trạng thái Customer có theo dõi Shop hay không.
  Stream<bool> watchIsFollowing(String shopId) {
    final customerId = _auth.currentUser?.uid;

    if (customerId == null || customerId.isEmpty) {
      return Stream<bool>.value(false);
    }

    return _shopRef(shopId).snapshots().asyncExpand((shopSnapshot) {
      if (!shopSnapshot.exists) {
        return Stream<bool>.value(false);
      }

      final ownerId = (shopSnapshot.data()?['ownerId'] ?? '').toString().trim();

      // Chủ Shop không được xem là đang theo dõi Shop của mình.
      if (ownerId == customerId) {
        return Stream<bool>.value(false);
      }

      return _followerRef(
        shopId: shopId,
        customerId: customerId,
      ).snapshots().map((snapshot) => snapshot.exists);
    });
  }

  // ============================================================
  // FOLLOWER COUNT
  // ============================================================

  /// Realtime số Customer hợp lệ đang theo dõi Shop.
  /// Không tính document tự theo dõi của chủ Shop.
  Stream<int> watchFollowerCount(String shopId) {
    final shopRef = _shopRef(shopId);

    return shopRef.snapshots().asyncExpand((shopSnapshot) {
      if (!shopSnapshot.exists) {
        return Stream<int>.value(0);
      }

      final ownerId = (shopSnapshot.data()?['ownerId'] ?? '').toString().trim();

      return _followers(shopId).snapshots().map((snapshot) {
        return snapshot.docs.where((doc) {
          final data = doc.data();
          final customerId = (data['customerId'] ?? doc.id).toString().trim();

          return customerId.isNotEmpty && customerId != ownerId;
        }).length;
      });
    });
  }

  // ============================================================
  // SELLER: FOLLOWER LIST
  // ============================================================

  /// Realtime danh sách ID Customer theo dõi Shop.
  /// Không dùng orderBy để vẫn đọc được document cũ
  /// chưa có trường followedAt.
  Stream<List<String>> watchFollowerIds(String shopId) {
    final shopRef = _shopRef(shopId);

    return shopRef.snapshots().asyncExpand((shopSnapshot) {
      if (!shopSnapshot.exists) {
        return Stream<List<String>>.value(const []);
      }

      final ownerId = (shopSnapshot.data()?['ownerId'] ?? '').toString().trim();

      return _followers(shopId).snapshots().map((snapshot) {
        final docs = snapshot.docs.where((doc) {
          final data = doc.data();
          final customerId = (data['customerId'] ?? doc.id).toString().trim();

          return customerId.isNotEmpty && customerId != ownerId;
        }).toList();

        docs.sort((a, b) {
          final aDate = _dateFromFollower(a.data());
          final bDate = _dateFromFollower(b.data());

          return bDate.compareTo(aDate);
        });

        return docs.map((doc) => doc.id).toList();
      });
    });
  }

  DateTime _dateFromFollower(Map<String, dynamic> data) {
    final value = data['followedAt'] ?? data['createdAt'];

    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Phân trang follower.
  /// Lưu ý: query này ưu tiên document mới có followedAt.
  Future<ShopFollowPage> fetchFollowersPage({
    required String shopId,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = defaultPageSize,
  }) async {
    if (limit <= 0) {
      throw ArgumentError('limit phải lớn hơn 0.');
    }

    final query = _followers(shopId).orderBy('followedAt', descending: true).limit(limit + 1);

    final pagedQuery = startAfter == null ? query : query.startAfterDocument(startAfter);

    final snapshot = await pagedQuery.get();

    final hasMore = snapshot.docs.length > limit;
    final documents = snapshot.docs.take(limit).toList();

    return ShopFollowPage(
      documents: documents,
      lastDocument: documents.isEmpty ? null : documents.last,
      hasMore: hasMore,
    );
  }

  // ============================================================
  // CUSTOMER: FOLLOWING SHOPS
  // ============================================================

  /// Realtime ID Shop Customer đang theo dõi.
  /// Loại bỏ dữ liệu tự theo dõi Shop của chính mình.
  Stream<List<String>> watchFollowingShopIds(String customerId) {
    final currentUserId = _auth.currentUser?.uid;

    if (currentUserId == null || currentUserId.isEmpty) {
      return Stream<List<String>>.value(const []);
    }

    final normalizedCustomerId = customerId.trim();

    if (normalizedCustomerId.isEmpty || normalizedCustomerId != currentUserId) {
      return Stream<List<String>>.value(const []);
    }

    return _db
        .collectionGroup('Followers')
        .where('customerId', isEqualTo: currentUserId)
        .snapshots()
        .asyncMap((snapshot) async {
          final shopIds = <String>{};

          for (final doc in snapshot.docs) {
            final shopId = doc.reference.parent.parent?.id ?? '';

            if (shopId.isEmpty) continue;

            final shopSnapshot = await _shopRef(shopId).get();

            if (!shopSnapshot.exists) continue;

            final shopData = shopSnapshot.data() ?? {};
            final ownerId = (shopData['ownerId'] ?? '').toString().trim();

            if (ownerId == currentUserId) continue;

            shopIds.add(shopId);
          }

          return shopIds.toList();
        });
  }

  /// Phân trang Shop Customer đang theo dõi.
  Future<ShopFollowPage> fetchFollowingPage({
    required String customerId,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = defaultPageSize,
  }) async {
    final currentUserId = _currentUserId;
    final normalizedCustomerId = customerId.trim();

    if (normalizedCustomerId != currentUserId) {
      throw StateError('Thông tin tài khoản không hợp lệ.');
    }

    if (limit <= 0) {
      throw ArgumentError('limit phải lớn hơn 0.');
    }

    Query<Map<String, dynamic>> query = _db
        .collectionGroup('Followers')
        .where('customerId', isEqualTo: currentUserId)
        .orderBy('createdAt', descending: true)
        .limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.get();

    return ShopFollowPage(
      documents: snapshot.docs,
      lastDocument: snapshot.docs.isEmpty ? null : snapshot.docs.last,
      hasMore: snapshot.docs.length == limit,
    );
  }

  // ============================================================
  // COUNT: CUSTOMER FOLLOWING
  // ============================================================

  /// Realtime số Shop Customer đang theo dõi.
  /// Dùng cùng nguồn dữ liệu với danh sách Shop.
  Stream<int> watchFollowingCount(String customerId) {
    return watchFollowingShopIds(customerId).map((shopIds) => shopIds.length);
  }
}
