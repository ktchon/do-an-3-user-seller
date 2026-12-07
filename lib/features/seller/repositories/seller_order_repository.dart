import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/seller_order_model.dart';

class SellerOrderRepository {
  SellerOrderRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _orders => _firestore.collection('Orders');

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('Notifications');

  // ============================================================
  // SHOP OWNERSHIP
  // ============================================================

  Future<void> _verifyShopOwnership(String shopId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Bạn chưa đăng nhập.');
    }

    final shopSnapshot = await _firestore.collection('Shops').doc(shopId).get();

    if (!shopSnapshot.exists) {
      throw Exception('Cửa hàng không tồn tại.');
    }

    final shopData = shopSnapshot.data();

    if (shopData == null || shopData['ownerId'] != user.uid || shopData['status'] != 'ACTIVE') {
      throw Exception('Bạn không có quyền quản lý cửa hàng này.');
    }
  }

  // ============================================================
  // ORDER STREAM
  // ============================================================

  Stream<List<SellerOrderModel>> getOrdersStream(String shopId) async* {
    await _verifyShopOwnership(shopId);

    yield* _orders.where('shopId', isEqualTo: shopId).snapshots().map((snapshot) {
      final result = snapshot.docs.map(SellerOrderModel.fromSnapshot).toList();

      result.sort((a, b) => b.orderDate.compareTo(a.orderDate));

      return result;
    });
  }

  // ============================================================
  // STATUS
  // ============================================================

  bool _canTransition(String current, String next) {
    switch (current) {
      case 'pending':
        return next == 'confirmed' || next == 'cancelled';

      case 'confirmed':
        return next == 'processing' || next == 'cancelled';

      case 'processing':
        return next == 'readyForPickup' || next == 'cancelled';

      default:
        return false;
    }
  }

  String _statusTitle(String status) {
    switch (status) {
      case 'confirmed':
        return 'Cửa hàng đã xác nhận đơn hàng';

      case 'processing':
        return 'Cửa hàng đang chuẩn bị hàng';

      case 'readyForPickup':
        return 'Đơn hàng đã sẵn sàng bàn giao cho Shipper';

      case 'cancelled':
        return 'Cửa hàng đã hủy đơn hàng';

      default:
        return 'Đơn hàng đang chờ xác nhận';
    }
  }

  Map<String, String> _notificationContent(String status) {
    switch (status) {
      case 'confirmed':
        return {
          'subtype': 'confirmed',
          'title': 'Đơn hàng đã được xác nhận',
          'body': 'Cửa hàng đã xác nhận đơn hàng của bạn.',
        };

      case 'processing':
        return {
          'subtype': 'packed',
          'title': 'Đơn hàng đang được chuẩn bị',
          'body': 'Cửa hàng đang chuẩn bị sản phẩm để giao cho bạn.',
        };

      case 'readyForPickup':
        return {
          'subtype': 'ready_for_pickup',
          'title': 'Đơn hàng đã sẵn sàng giao',
          'body': 'Cửa hàng đã chuẩn bị xong đơn hàng và đang chờ Shipper đến nhận.',
        };

      case 'cancelled':
        return {
          'subtype': 'failed',
          'title': 'Đơn hàng đã bị hủy',
          'body': 'Cửa hàng đã hủy đơn hàng của bạn.',
        };

      default:
        return {
          'subtype': 'updated',
          'title': 'Cập nhật đơn hàng',
          'body': 'Đơn hàng của bạn vừa được cập nhật trạng thái.',
        };
    }
  }

  // ============================================================
  // RESTORE STOCK
  // ============================================================

  Future<void> _restoreStock({
    required Transaction transaction,
    required String shopId,
    required List<dynamic> rawItems,
    required bool restoreToStock,
  }) async {
    if (rawItems.isEmpty) {
      throw Exception('Không tìm thấy sản phẩm trong đơn hàng.');
    }

    final productIds = rawItems
        .whereType<Map>()
        .map((item) => (item['productId'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();

    final productSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};

    // Đọc tất cả sản phẩm trước khi ghi.
    for (final productId in productIds) {
      final ref = _firestore.collection('Products').doc(productId);
      productSnapshots[productId] = await transaction.get(ref);
    }

    final productUpdates = <String, Map<String, dynamic>>{};

    for (final rawItem in rawItems) {
      if (rawItem is! Map) continue;

      final item = Map<String, dynamic>.from(rawItem);
      final productId = (item['productId'] ?? '').toString();
      final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
      final variationId = (item['variationId'] ?? '').toString();

      if (productId.isEmpty || quantity <= 0) {
        throw Exception('Dữ liệu sản phẩm trong đơn hàng không hợp lệ.');
      }

      final productSnapshot = productSnapshots[productId];

      if (productSnapshot == null || !productSnapshot.exists) {
        throw Exception('Không tìm thấy sản phẩm $productId để hoàn kho.');
      }

      final productData = productSnapshot.data();

      if (productData == null) {
        throw Exception('Dữ liệu sản phẩm $productId không hợp lệ.');
      }

      final productShopId = (productData['shopId'] ?? productData['ShopId'] ?? '').toString();

      if (productShopId != shopId) {
        throw Exception('Sản phẩm $productId không thuộc cửa hàng này.');
      }

      final updateData = productUpdates.putIfAbsent(productId, () => <String, dynamic>{});

      final stockKey = productData.containsKey('stock') ? 'stock' : 'Stock';
      final soldKey = productData.containsKey('sold') ? 'sold' : 'Sold';

      final currentSold =
          (updateData[soldKey] as num?)?.toInt() ?? (productData[soldKey] as num?)?.toInt() ?? 0;

      updateData[soldKey] = (currentSold - quantity).clamp(0, 1 << 30);

      if (restoreToStock) {
        final currentStock =
            (updateData[stockKey] as num?)?.toInt() ??
            (productData[stockKey] as num?)?.toInt() ??
            0;

        updateData[stockKey] = currentStock + quantity;
      }

      if (variationId.isNotEmpty) {
        final variationsKey = productData.containsKey('productVariations')
            ? 'productVariations'
            : 'ProductVariations';

        final rawVariations = updateData[variationsKey] ?? productData[variationsKey];

        if (rawVariations is! List) {
          throw Exception('Không tìm thấy danh sách biến thể của $productId.');
        }

        final variations = rawVariations
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        final variationIndex = variations.indexWhere((variation) {
          return (variation['Id'] ?? variation['id'] ?? '').toString() == variationId;
        });

        if (variationIndex == -1) {
          throw Exception('Không tìm thấy biến thể $variationId.');
        }

        final variation = variations[variationIndex];

        final variationStockKey = variation.containsKey('stock') ? 'stock' : 'Stock';
        final variationSoldKey = variation.containsKey('sold') ? 'sold' : 'Sold';

        final currentVariationStock = (variation[variationStockKey] as num?)?.toInt() ?? 0;

        final currentVariationSold = (variation[variationSoldKey] as num?)?.toInt() ?? 0;

        variations[variationIndex] = {
          ...variation,
          if (restoreToStock) variationStockKey: currentVariationStock + quantity,
          variationSoldKey: (currentVariationSold - quantity).clamp(0, 1 << 30),
        };
        updateData[variationsKey] = variations;
      }
    }

    // Ghi sau khi đã đọc tất cả sản phẩm.
    for (final entry in productUpdates.entries) {
      transaction.update(_firestore.collection('Products').doc(entry.key), entry.value);
    }
  }

  // ============================================================
  // UPDATE ORDER STATUS
  // ============================================================

  Future<void> updateOrderStatus({
    required String shopId,
    required String orderId,
    required String newStatus,
    String? cancelReason,
  }) async {
    await _verifyShopOwnership(shopId);

    final normalizedStatus = newStatus.trim();

    const validStatuses = {'confirmed', 'processing', 'readyForPickup', 'cancelled'};

    if (!validStatuses.contains(normalizedStatus)) {
      throw Exception('Trạng thái đơn hàng không hợp lệ.');
    }

    final orderRef = _orders.doc(orderId);

    // ID thông báo ổn định để tránh tạo thông báo trùng.
    final notificationRef = _notifications.doc('${orderId}_$normalizedStatus');

    await _firestore.runTransaction((transaction) async {
      // READ PHASE
      final orderSnapshot = await transaction.get(orderRef);

      if (!orderSnapshot.exists) {
        throw Exception('Đơn hàng không tồn tại.');
      }

      final data = orderSnapshot.data();

      if (data == null || data['shopId'] != shopId) {
        throw Exception('Bạn không có quyền cập nhật đơn hàng này.');
      }

      final currentStatus = (data['orderStatus'] ?? data['status'] ?? 'pending').toString().trim();

      if (!_canTransition(currentStatus, normalizedStatus)) {
        throw Exception(
          'Không thể chuyển trạng thái từ $currentStatus '
          'sang $normalizedStatus.',
        );
      }

      final paymentStatus = (data['paymentStatus'] ?? 'unpaid').toString().toLowerCase();

      if (normalizedStatus == 'cancelled' && paymentStatus != 'unpaid') {
        throw Exception(
          'Không thể hủy đơn hàng đã thanh toán. '
          'Vui lòng xử lý theo quy trình hoàn trả.',
        );
      }

      // Đọc notification trước khi ghi.
      final notificationSnapshot = await transaction.get(notificationRef);

      // Nếu hủy đơn, đọc và hoàn kho trong transaction.
      if (normalizedStatus == 'cancelled') {
        final rawItems = data['items'];

        if (rawItems is! List) {
          throw Exception('Dữ liệu sản phẩm trong đơn hàng không hợp lệ.');
        }

        await _restoreStock(
          transaction: transaction,
          shopId: shopId,
          rawItems: rawItems,
          restoreToStock: true,
        );
      }

      final timeline = List<Map<String, dynamic>>.from(
        (data['timeline'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)),
      );

      final now = Timestamp.now();

      timeline.add({
        'status': normalizedStatus,
        'title': _statusTitle(normalizedStatus),
        'time': now,
      });

      final userId = (data['userId'] ?? '').toString();

      if (userId.isEmpty) {
        throw Exception('Không tìm thấy thông tin khách hàng của đơn hàng.');
      }

      // WRITE PHASE
      transaction.update(orderRef, {
        'orderStatus': normalizedStatus,
        'timeline': timeline,
        'updatedAt': FieldValue.serverTimestamp(),
        if (normalizedStatus == 'cancelled') 'cancelReason': cancelReason?.trim() ?? '',
      });

      if (!notificationSnapshot.exists) {
        final content = _notificationContent(normalizedStatus);

        transaction.set(notificationRef, {
          'userId': userId,
          'type': 'order',
          'subtype': content['subtype'],
          'title': content['title'],
          'body': content['body'],
          'image': null,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'data': {'orderId': orderId, 'shopId': shopId, 'orderStatus': normalizedStatus},
        });
      }
    });
  }

  Future<void> resolveReturnedOrder({
    required String shopId,
    required String orderId,
    required String decision,
  }) async {
    await _verifyShopOwnership(shopId);

    const validDecisions = {'restocked', 'discarded'};

    if (!validDecisions.contains(decision)) {
      throw Exception('Lựa chọn xử lý hàng hoàn không hợp lệ.');
    }

    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Bạn chưa đăng nhập.');
    }

    final orderRef = _orders.doc(orderId);
    final notificationRef = _notifications.doc('${orderId}_return_$decision');

    await _firestore.runTransaction((transaction) async {
      // READ PHASE
      final orderSnapshot = await transaction.get(orderRef);

      if (!orderSnapshot.exists) {
        throw Exception('Đơn hàng không tồn tại.');
      }

      final data = orderSnapshot.data();

      if (data == null || data['shopId'] != shopId) {
        throw Exception('Bạn không có quyền xử lý đơn hàng này.');
      }

      final shippingStatus = (data['shippingStatus'] ?? '').toString().trim();

      if (shippingStatus != 'returned') {
        throw Exception('Chỉ được xử lý khi Shipper đã bàn giao hàng về cửa hàng.');
      }

      final currentReturnStatus = (data['returnStatus'] ?? 'pending').toString().trim();

      if (currentReturnStatus != 'pending') {
        throw Exception('Hàng hoàn đã được xử lý trước đó.');
      }

      final rawItems = data['items'];

      if (rawItems is! List || rawItems.isEmpty) {
        throw Exception('Không tìm thấy sản phẩm trong đơn hàng.');
      }

      final userId = (data['userId'] ?? '').toString();

      if (userId.isEmpty) {
        throw Exception('Không tìm thấy thông tin khách hàng.');
      }

      final notificationSnapshot = await transaction.get(notificationRef);

      // Chỉ cộng tồn kho khi Seller xác nhận nhận lại hàng.
      // Cả hai lựa chọn đều giảm số lượng đã bán.
      await _restoreStock(
        transaction: transaction,
        shopId: shopId,
        rawItems: rawItems,
        restoreToStock: decision == 'restocked',
      );

      final timeline = List<Map<String, dynamic>>.from(
        (data['timeline'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)),
      );

      final title = decision == 'restocked'
          ? 'Cửa hàng đã nhận lại hàng hoàn vào kho'
          : 'Cửa hàng đã xác nhận loại bỏ hàng hoàn';

      timeline.add({
        'status': 'return_$decision',
        'type': 'return',
        'returnStatus': decision,
        'title': title,
        'time': Timestamp.now(),
      });

      // WRITE PHASE
      transaction.update(orderRef, {
        'returnStatus': decision,
        'returnDecisionAt': FieldValue.serverTimestamp(),
        'returnDecisionBy': user.uid,
        'timeline': timeline,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!notificationSnapshot.exists) {
        transaction.set(notificationRef, {
          'userId': userId,
          'type': 'order',
          'subtype': 'return_$decision',
          'title': title,
          'body': decision == 'restocked'
              ? 'Cửa hàng đã xác nhận nhận lại hàng hoàn.'
              : 'Cửa hàng đã xác nhận loại bỏ hàng hoàn.',
          'image': null,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'data': {'orderId': orderId, 'shopId': shopId, 'returnStatus': decision},
        });
      }
    });
  }
}
