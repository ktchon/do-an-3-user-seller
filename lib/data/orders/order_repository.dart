import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/repositories/authentication/authentication_repository.dart';
import 'package:shop_app/features/customer/models/order_model.dart';
import 'package:shop_app/utils/constants/enums.dart';

class OrderRepository extends GetxController {
  static OrderRepository get instance => Get.find();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _orders => _db.collection('Orders');

  CollectionReference<Map<String, dynamic>> get _products => _db.collection('Products');

  CollectionReference<Map<String, dynamic>> _legacyOrders(String userId) =>
      _db.collection('Users').doc(userId).collection('Orders');

  // ---------------------------------------------------------------------------
  // READ CUSTOMER ORDERS
  // ---------------------------------------------------------------------------

  /// Theo dõi tất cả đơn hàng của Customer theo thời gian thực.
  Stream<List<OrderModel>> watchUserOrders() {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      return Stream.error('Không tìm thấy thông tin người dùng.');
    }

    late final StreamController<List<OrderModel>> controller;

    final snapshots = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{
      'Orders': [],
      'ShopOrders': [],
      'LegacyOrders': [],
    };

    final loadedSources = <String>{};
    final subscriptions = <StreamSubscription>[];

    void emitOrders() {
      if (loadedSources.length != snapshots.length) return;

      final ordersById = <String, OrderModel>{};

      // Đơn COD và đơn con QR.
      for (final key in ['Orders', 'ShopOrders']) {
        for (final doc in snapshots[key]!) {
          final data = doc.data();

          if (data['userId']?.toString() != userId) continue;

          ordersById[doc.id] = OrderModel.fromSnapshot(doc);
        }
      }

      // Tìm các đơn QR cha đã được tách thành ShopOrders.
      final splitParentIds = <String>{};

      for (final doc in snapshots['ShopOrders']!) {
        final data = doc.data();

        final parentId = (data['parentOrderId'] ?? '').toString().trim();

        if (parentId.isNotEmpty) {
          splitParentIds.add(parentId);
        }
      }

      // Đơn legacy: chỉ ẩn đơn cha QR khi đã có đơn con.
      for (final doc in snapshots['LegacyOrders']!) {
        if (splitParentIds.contains(doc.id)) continue;

        final hasLegacyChildren = snapshots['ShopOrders']!.any(
          (child) => child.id.startsWith('${doc.id}_'),
        );

        if (hasLegacyChildren) continue;

        ordersById.putIfAbsent(doc.id, () => OrderModel.fromSnapshot(doc));
      }

      final result = ordersById.values.where((order) => order.items.isNotEmpty).toList()
        ..sort((a, b) => b.orderDate.compareTo(a.orderDate));

      if (!controller.isClosed) {
        controller.add(result);
      }
    }

    void listenQuery(String key, Query<Map<String, dynamic>> query) {
      subscriptions.add(
        query.snapshots().listen(
          (snapshot) {
            snapshots[key] = snapshot.docs;
            loadedSources.add(key);
            emitOrders();
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        ),
      );
    }

    controller = StreamController<List<OrderModel>>(
      onListen: () {
        listenQuery('Orders', _orders.where('userId', isEqualTo: userId));

        listenQuery('ShopOrders', _shopOrders.where('userId', isEqualTo: userId));

        listenQuery('LegacyOrders', _legacyOrders(userId));
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );

    return controller.stream;
  }

  /// Theo dõi đơn hàng theo ID, tự xác định collection.
  Stream<OrderModel> watchOrderById({required String userId, required String orderId}) async* {
    if (userId.trim().isEmpty || orderId.trim().isEmpty) {
      throw Exception('Thông tin đơn hàng không hợp lệ.');
    }

    final candidates = <DocumentReference<Map<String, dynamic>>>[
      _orders.doc(orderId),
      _shopOrders.doc(orderId),
      _legacyOrders(userId).doc(orderId),
    ];

    DocumentReference<Map<String, dynamic>>? target;

    for (final reference in candidates) {
      final snapshot = await reference.get();

      if (!snapshot.exists) continue;

      final data = snapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền xem đơn hàng này.');
      }

      target = reference;
      break;
    }

    if (target == null) {
      throw Exception('Không tìm thấy đơn hàng.');
    }

    yield* target.snapshots().map((snapshot) {
      if (!snapshot.exists) {
        throw Exception('Đơn hàng không còn tồn tại.');
      }

      final data = snapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền xem đơn hàng này.');
      }

      return OrderModel.fromSnapshot(snapshot);
    });
  }

  /// Giữ API theo collection cụ thể nếu nơi khác đang sử dụng.
  Stream<OrderModel> watchOrder({
    required String userId,
    required String orderId,
    required String collection,
  }) {
    final CollectionReference<Map<String, dynamic>> source;

    switch (collection) {
      case 'ShopOrders':
        source = _shopOrders;
        break;
      case 'LegacyOrders':
        source = _legacyOrders(userId);
        break;
      case 'Orders':
        source = _orders;
        break;
      default:
        return Stream.error('Collection đơn hàng không hợp lệ.');
    }

    return source.doc(orderId).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        throw Exception('Đơn hàng không còn tồn tại.');
      }

      final data = snapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền xem đơn hàng này.');
      }

      return OrderModel.fromSnapshot(snapshot);
    });
  }

  Future<List<OrderModel>> fetchUserOrders() async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy thông tin người dùng.');
    }

    try {
      final results = await Future.wait([
        _orders.where('userId', isEqualTo: userId).get(),
        _shopOrders.where('userId', isEqualTo: userId).get(),
        _legacyOrders(userId).get(),
      ]);

      final canonicalSnapshot = results[0] as QuerySnapshot<Map<String, dynamic>>;
      final shopSnapshot = results[1] as QuerySnapshot<Map<String, dynamic>>;
      final legacySnapshot = results[2] as QuerySnapshot<Map<String, dynamic>>;

      final ordersById = <String, OrderModel>{};

      // 1. Đơn COD mới trong Orders.
      for (final doc in canonicalSnapshot.docs) {
        ordersById[doc.id] = OrderModel.fromSnapshot(doc);
      }

      // 2. Đơn con QR trong ShopOrders.
      final shopParentIds = <String>{};

      for (final doc in shopSnapshot.docs) {
        final data = doc.data();

        final parentOrderId = (data['parentOrderId'] ?? '').toString().trim();

        if (parentOrderId.isNotEmpty) {
          shopParentIds.add(parentOrderId);
        }

        ordersById[doc.id] = OrderModel.fromSnapshot(doc);
      }

      // 3. Đơn legacy.
      for (final doc in legacySnapshot.docs) {
        // Nếu đơn tổng đã được tách thành ShopOrders thì không hiển thị
        // thêm đơn tổng để tránh Customer nhìn thấy hai lần.
        final hasShopChildren =
            shopParentIds.contains(doc.id) ||
            shopSnapshot.docs.any((child) => child.id.startsWith('${doc.id}_'));

        if (hasShopChildren) continue;

        ordersById.putIfAbsent(doc.id, () => OrderModel.fromSnapshot(doc));
      }

      final result = ordersById.values.where((order) => order.items.isNotEmpty).toList()
        ..sort((a, b) => b.orderDate.compareTo(a.orderDate));

      return result;
    } catch (e) {
      throw Exception('Không thể tải danh sách đơn hàng: $e');
    }
  }

  Future<OrderModel> fetchOrderById(String orderId, {String? collection}) async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy thông tin người dùng.');
    }

    if (orderId.trim().isEmpty) {
      throw Exception('Mã đơn hàng không hợp lệ.');
    }

    // Ưu tiên Orders: đơn COD mới.
    final canonicalSnapshot = await _orders.doc(orderId).get();

    if (canonicalSnapshot.exists) {
      final data = canonicalSnapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền xem đơn hàng này.');
      }

      return OrderModel.fromSnapshot(canonicalSnapshot);
    }

    // Đơn QR đã tách theo Shop.
    final shopSnapshot = await _shopOrders.doc(orderId).get();

    if (shopSnapshot.exists) {
      final data = shopSnapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền xem đơn hàng này.');
      }

      return OrderModel.fromSnapshot(shopSnapshot);
    }

    // Đơn QR hoặc dữ liệu cũ chưa tách.
    final legacySnapshot = await _legacyOrders(userId).doc(orderId).get();

    if (legacySnapshot.exists) {
      return OrderModel.fromSnapshot(legacySnapshot);
    }

    throw Exception('Không tìm thấy đơn hàng.');
  }
  // ---------------------------------------------------------------------------
  // SAVE ORDER
  // ---------------------------------------------------------------------------

  /// COD: tạo một Order riêng cho từng Shop trong collection Orders.
  ///
  /// QR/bank_transfer: giữ luồng legacy Users/{userId}/Orders.
  ///
  /// createShopOrders được giữ để tương thích với các lời gọi cũ.
  Future<void> saveOrder(OrderModel order, String userId, {bool createShopOrders = true}) async {
    if (userId.trim().isEmpty) {
      throw Exception('User ID không hợp lệ.');
    }

    if (order.items.isEmpty) {
      throw Exception('Đơn hàng không có sản phẩm.');
    }

    final paymentMethod = order.paymentMethod.trim().toLowerCase();

    final isLegacyPayment =
        !createShopOrders ||
        paymentMethod == 'bank_transfer' ||
        paymentMethod == 'chuyển khoản ngân hàng';

    if (isLegacyPayment) {
      await _saveLegacyOrder(order, userId);
      return;
    }

    await _saveCodOrders(order, userId);
  }

  // ---------------------------------------------------------------------------
  // COD: ONE ORDER PER SHOP
  // ---------------------------------------------------------------------------

  Future<void> _saveCodOrders(OrderModel order, String userId) async {
    final groupedItems = <String, List<dynamic>>{};

    for (final item in order.items) {
      final shopId = item.shopId.trim();

      if (shopId.isEmpty) {
        throw Exception(
          'Sản phẩm "${item.title}" chưa có shopId. '
          'Không thể tạo đơn hàng cho Shop.',
        );
      }

      if (item.quantity <= 0) {
        throw Exception('Số lượng sản phẩm không hợp lệ: ${item.title}.');
      }

      groupedItems.putIfAbsent(shopId, () => []).add(item);
    }

    if (groupedItems.isEmpty) {
      throw Exception('Không tìm thấy Shop hợp lệ trong giỏ hàng.');
    }

    final shopSubtotals = <String, double>{};

    for (final entry in groupedItems.entries) {
      shopSubtotals[entry.key] = entry.value.fold<double>(
        0,
        (total, item) => total + item.price * item.quantity,
      );
    }

    final totalItemsSubtotal = shopSubtotals.values.fold<double>(
      0,
      (total, value) => total + value,
    );

    if (totalItemsSubtotal <= 0) {
      throw Exception('Tổng giá trị sản phẩm không hợp lệ.');
    }

    // Giữ ID cũ cho Shop đầu tiên để hạn chế ảnh hưởng các luồng
    // đang sử dụng order.id; các Shop còn lại dùng ID Firestore tự sinh.
    final shopIds = groupedItems.keys.toList();
    final orderRefs = <String, DocumentReference<Map<String, dynamic>>>{};

    for (int i = 0; i < shopIds.length; i++) {
      final shopId = shopIds[i];

      orderRefs[shopId] = i == 0 ? _orders.doc(order.id) : _orders.doc();
    }

    await _db.runTransaction((transaction) async {
      // Đọc và chuẩn bị tồn kho trước khi ghi bất kỳ document nào.
      final productStates = await _readProductStates(transaction, order.items);

      _reserveStock(order.items, productStates);

      // Ghi tồn kho.
      for (final state in productStates.values) {
        transaction.update(state.reference, state.updates);
      }

      // Tạo Order độc lập cho từng Shop.
      double allocatedTotal = 0;

      for (int i = 0; i < shopIds.length; i++) {
        final shopId = shopIds[i];
        final items = groupedItems[shopId]!;
        final subtotal = shopSubtotals[shopId]!;

        final isLastShop = i == shopIds.length - 1;

        final shopTotal = isLastShop
            ? order.totalAmount - allocatedTotal
            : order.totalAmount * subtotal / totalItemsSubtotal;

        allocatedTotal += shopTotal;

        final shopDiscount = (subtotal - shopTotal).clamp(0.0, double.infinity);

        final orderRef = orderRefs[shopId]!;

        final orderData = <String, dynamic>{
          ...order.toJson(),
          'id': orderRef.id,
          'userId': userId,
          'shopId': shopId,
          'items': items.map((item) => item.toJson()).toList(),
          'itemsSubtotal': subtotal,
          'discountAmount': shopDiscount,
          'totalAmount': shopTotal,
          'orderStatus': OrderProcessingStatus.pending.name,
          'shippingStatus': ShippingStatus.awaitingPickup.name,
          'paymentStatus': PaymentStatus.unpaid.name,
          'returnStatus': ReturnStatus.none.name,

          // Tương thích các màn hình cũ.
          'status': OrderStatus.pending.name,

          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'checkoutGroupId': order.id,
        };

        transaction.set(orderRef, orderData);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // LEGACY ORDER: QR / BANK TRANSFER
  // ---------------------------------------------------------------------------

  Future<void> _saveLegacyOrder(OrderModel order, String userId) async {
    final orderRef = _legacyOrders(userId).doc(order.id);

    await _db.runTransaction((transaction) async {
      final existingOrder = await transaction.get(orderRef);

      if (existingOrder.exists) {
        throw Exception('Mã đơn hàng đã tồn tại: ${order.id}.');
      }

      final productStates = await _readProductStates(transaction, order.items);

      _reserveStock(order.items, productStates);

      for (final state in productStates.values) {
        transaction.update(state.reference, state.updates);
      }

      transaction.set(orderRef, {
        ...order.toJson(),
        'userId': userId,
        'createdAt': FieldValue.serverTimestamp(),
        'status': OrderStatus.pending.name,
      });
    });
  }

  // ---------------------------------------------------------------------------
  // STOCK: READ DISTINCT PRODUCTS
  // ---------------------------------------------------------------------------

  Future<Map<String, _ProductStockState>> _readProductStates(
    Transaction transaction,
    List<dynamic> items,
  ) async {
    final productIds = items
        .map((item) => item.productId.toString().trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    if (productIds.isEmpty) {
      throw Exception('Không có productId hợp lệ trong đơn hàng.');
    }

    final states = <String, _ProductStockState>{};

    // Mỗi sản phẩm chỉ đọc một lần.
    for (final productId in productIds) {
      final ref = _products.doc(productId);
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        throw Exception('Sản phẩm không tồn tại: $productId.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw Exception('Dữ liệu sản phẩm không hợp lệ: $productId.');
      }

      states[productId] = _ProductStockState(reference: ref, data: Map<String, dynamic>.from(data));
    }

    return states;
  }

  // ---------------------------------------------------------------------------
  // STOCK: RESERVE
  // ---------------------------------------------------------------------------

  void _reserveStock(List<dynamic> items, Map<String, _ProductStockState> states) {
    for (final item in items) {
      final productId = item.productId.toString();
      final state = states[productId];

      if (state == null) {
        throw Exception('Không tìm thấy dữ liệu tồn kho: $productId.');
      }

      final quantity = item.quantity as int;

      if (quantity <= 0) {
        throw Exception('Số lượng đặt mua không hợp lệ.');
      }

      final productData = state.data;
      final productType = _readProductType(productData);
      final isVariable = productType == 'variable';

      final stockKey = _existingKey(productData, 'stock', 'Stock');
      final soldKey = _existingKey(productData, 'sold', 'Sold');

      if (!isVariable) {
        final currentStock = _readInt(productData[stockKey]);

        if (currentStock < quantity) {
          throw Exception('Sản phẩm "${item.title}" không đủ tồn kho.');
        }

        productData[stockKey] = currentStock - quantity;
      } else {
        final variationId = (item.variationId ?? '').trim();

        if (variationId.isEmpty) {
          throw Exception('Vui lòng chọn biến thể cho sản phẩm "${item.title}".');
        }

        final variationsKey = _existingKey(productData, 'productVariations', 'ProductVariations');

        final rawVariations = productData[variationsKey];

        if (rawVariations is! List) {
          throw Exception('Danh sách biến thể không hợp lệ: ${item.title}.');
        }

        final variations = rawVariations
            .map((value) => Map<String, dynamic>.from(value as Map))
            .toList();

        final variationIndex = variations.indexWhere((variation) {
          final id = (variation['id'] ?? variation['Id'] ?? '').toString();
          return id == variationId;
        });

        if (variationIndex < 0) {
          throw Exception('Không tìm thấy biến thể của "${item.title}".');
        }

        final variation = variations[variationIndex];

        final variationStockKey = variation.containsKey('stock') ? 'stock' : 'Stock';

        final variationSoldKey = variation.containsKey('sold') ? 'sold' : 'Sold';

        final currentStock = _readInt(variation[variationStockKey]);

        if (currentStock < quantity) {
          throw Exception('Biến thể ${item.title} không đủ tồn kho.');
        }

        variation[variationStockKey] = currentStock - quantity;
        variation[variationSoldKey] = _readInt(variation[variationSoldKey]) + quantity;

        variations[variationIndex] = variation;
        productData[variationsKey] = variations;
      }

      // Sold tổng được cập nhật đúng một lần trên state đang tích lũy.
      productData[soldKey] = _readInt(productData[soldKey]) + quantity;

      state.updates[stockKey] = productData[stockKey];
      state.updates[soldKey] = productData[soldKey];

      if (isVariable) {
        final variationsKey = _existingKey(productData, 'productVariations', 'ProductVariations');

        state.updates[variationsKey] = productData[variationsKey];
      }
    }
  }

  // ---------------------------------------------------------------------------
  // CANCEL ORDER AND RESTORE STOCK
  // ---------------------------------------------------------------------------

  Future<void> cancelOrder({
    required String userId,
    required String orderId,
    required String reason,
  }) async {
    if (userId.trim().isEmpty || orderId.trim().isEmpty) {
      throw Exception('Thông tin đơn hàng không hợp lệ.');
    }

    final canonicalRef = _orders.doc(orderId);
    final legacyRef = _legacyOrders(userId).doc(orderId);
    final shopOrderRef = _shopOrders.doc(orderId);

    await _db.runTransaction((transaction) async {
      // Đọc cả hai đường dẫn để hỗ trợ đơn mới và đơn legacy.
      final canonicalSnapshot = await transaction.get(canonicalRef);
      final shopOrderSnapshot = await transaction.get(shopOrderRef);
      final legacySnapshot = await transaction.get(legacyRef);

      final isCanonical = canonicalSnapshot.exists;
      final isShopOrder = !isCanonical && shopOrderSnapshot.exists;
      final isLegacy = !isCanonical && !isShopOrder && legacySnapshot.exists;

      if (!isCanonical && !isShopOrder && !isLegacy) {
        throw Exception('Đơn hàng không tồn tại.');
      }

      final orderData = isCanonical
          ? canonicalSnapshot.data()!
          : isShopOrder
          ? shopOrderSnapshot.data()!
          : legacySnapshot.data()!;

      if (!isCanonical && !legacySnapshot.exists) {
        throw Exception('Đơn hàng không tồn tại.');
      }

      if ((orderData['userId'] ?? userId).toString() != userId) {
        throw Exception('Bạn không có quyền hủy đơn hàng này.');
      }

      final currentOrderStatus = (orderData['orderStatus'] ?? orderData['status'] ?? 'pending')
          .toString()
          .toLowerCase();

      if (currentOrderStatus == 'cancelled') {
        throw Exception('Đơn hàng đã được hủy trước đó.');
      }

      if (currentOrderStatus != 'pending' && currentOrderStatus != 'confirmed') {
        throw Exception('Đơn hàng đã được xử lý, không thể hủy.');
      }

      final paymentStatus =
          (orderData['paymentStatus'] ?? (orderData['status'] == 'paid' ? 'paid' : 'unpaid'))
              .toString();

      if (paymentStatus == PaymentStatus.paid.name) {
        throw Exception('Đơn đã thanh toán. Không thể hủy theo luồng COD.');
      }

      final rawItems = orderData['items'];

      if (rawItems is! List || rawItems.isEmpty) {
        throw Exception('Đơn hàng không có dữ liệu sản phẩm để hoàn kho.');
      }

      final items = rawItems.map((value) => Map<String, dynamic>.from(value as Map)).toList();

      final productIds = items
          .map((item) => (item['productId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      final states = <String, _ProductStockState>{};

      // Đọc tất cả sản phẩm trước khi ghi.
      for (final productId in productIds) {
        final ref = _products.doc(productId);
        final snapshot = await transaction.get(ref);

        if (!snapshot.exists || snapshot.data() == null) {
          throw Exception('Không thể hoàn kho vì sản phẩm $productId không tồn tại.');
        }

        states[productId] = _ProductStockState(
          reference: ref,
          data: Map<String, dynamic>.from(snapshot.data()!),
        );
      }

      // Tích lũy hoàn kho theo state, tránh ghi đè biến thể.
      for (final item in items) {
        final productId = (item['productId'] ?? '').toString();
        final quantity = _readInt(item['quantity']);

        if (productId.isEmpty || quantity <= 0) {
          throw Exception('Dữ liệu sản phẩm trong đơn không hợp lệ.');
        }

        final state = states[productId]!;

        final data = state.data;
        final stockKey = _existingKey(data, 'stock', 'Stock');
        final soldKey = _existingKey(data, 'sold', 'Sold');

        final productType = _readProductType(data);
        final variationId = (item['variationId'] ?? '').toString().trim();

        if (productType == 'variable' && variationId.isNotEmpty) {
          final variationsKey = _existingKey(data, 'productVariations', 'ProductVariations');

          final rawVariations = data[variationsKey];

          if (rawVariations is! List) {
            throw Exception('Dữ liệu biến thể không hợp lệ khi hoàn kho.');
          }

          final variations = rawVariations
              .map((value) => Map<String, dynamic>.from(value as Map))
              .toList();

          final index = variations.indexWhere((variation) {
            final id = (variation['id'] ?? variation['Id'] ?? '').toString();
            return id == variationId;
          });

          if (index < 0) {
            throw Exception('Không tìm thấy biến thể để hoàn kho.');
          }

          final variation = variations[index];
          final variationStockKey = variation.containsKey('stock') ? 'stock' : 'Stock';
          final variationSoldKey = variation.containsKey('sold') ? 'sold' : 'Sold';

          variation[variationStockKey] = _readInt(variation[variationStockKey]) + quantity;

          variation[variationSoldKey] = (_readInt(variation[variationSoldKey]) - quantity).clamp(
            0,
            1 << 31,
          );

          variations[index] = variation;
          data[variationsKey] = variations;
          state.updates[variationsKey] = variations;
        } else {
          data[stockKey] = _readInt(data[stockKey]) + quantity;
          state.updates[stockKey] = data[stockKey];
        }

        data[soldKey] = (_readInt(data[soldKey]) - quantity).clamp(0, 1 << 31);

        state.updates[soldKey] = data[soldKey];
      }

      for (final state in states.values) {
        if (state.updates.isNotEmpty) {
          transaction.update(state.reference, state.updates);
        }
      }

      final targetRef = isCanonical
          ? canonicalRef
          : isShopOrder
          ? shopOrderRef
          : legacyRef;

      final now = Timestamp.now();
      final timeline = List<dynamic>.from(orderData['timeline'] ?? []);

      timeline.add({
        'status': OrderStatus.cancelled.name,
        'title': 'Đơn hàng đã được hủy',
        'time': now,
      });

      final updateData = <String, dynamic>{
        'status': OrderStatus.cancelled.name,
        'cancelReason': reason,
        'cancelledAt': FieldValue.serverTimestamp(),
        'timeline': timeline,
      };

      if (isCanonical || isShopOrder) {
        updateData.addAll({
          'orderStatus': OrderProcessingStatus.cancelled.name,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      transaction.update(targetRef, updateData);
    });
  }

  // ---------------------------------------------------------------------------
  // TRACK ORDER
  // ---------------------------------------------------------------------------

  Stream<OrderModel> trackOrder(String orderId) async* {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy thông tin người dùng.');
    }

    final canonicalRef = _orders.doc(orderId);
    final canonicalSnapshot = await canonicalRef.get();

    if (canonicalSnapshot.exists) {
      final data = canonicalSnapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền theo dõi đơn hàng này.');
      }

      yield* canonicalRef.snapshots().map((snapshot) => OrderModel.fromSnapshot(snapshot));
      return;
    }

    final shopOrderRef = _shopOrders.doc(orderId);
    final shopOrderSnapshot = await shopOrderRef.get();

    if (shopOrderSnapshot.exists) {
      final data = shopOrderSnapshot.data();

      if (data == null || data['userId']?.toString() != userId) {
        throw Exception('Bạn không có quyền theo dõi đơn hàng này.');
      }

      yield* shopOrderRef.snapshots().map((snapshot) => OrderModel.fromSnapshot(snapshot));
      return;
    }

    final legacyRef = _legacyOrders(userId).doc(orderId);
    final legacySnapshot = await legacyRef.get();

    if (!legacySnapshot.exists) {
      throw Exception('Đơn hàng không tồn tại.');
    }

    yield* legacyRef.snapshots().map((snapshot) => OrderModel.fromSnapshot(snapshot));
  }

  // ---------------------------------------------------------------------------
  // UPDATE LEGACY ORDER STATUS
  // ---------------------------------------------------------------------------

  /// API tương thích với code cũ.
  ///
  /// Seller không được dùng hàm này để cập nhật trạng thái vận chuyển.
  Future<void> updateStatus(String orderId, OrderStatus status) async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy người dùng.');
    }

    if (status == OrderStatus.shipped || status == OrderStatus.delivered) {
      throw Exception('Trạng thái vận chuyển chỉ được cập nhật bởi Shipper.');
    }

    final canonicalRef = _orders.doc(orderId);
    final legacyRef = _legacyOrders(userId).doc(orderId);

    final canonicalSnapshot = await canonicalRef.get();
    final targetRef = canonicalSnapshot.exists ? canonicalRef : legacyRef;

    final updateData = <String, dynamic>{
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
      'timeline': FieldValue.arrayUnion([
        {'status': status.name, 'title': _getTitle(status), 'time': Timestamp.now()},
      ]),
    };

    if (canonicalSnapshot.exists) {
      switch (status) {
        case OrderStatus.pending:
          updateData['orderStatus'] = OrderProcessingStatus.pending.name;
          break;
        case OrderStatus.confirmed:
          updateData['orderStatus'] = OrderProcessingStatus.confirmed.name;
          break;
        case OrderStatus.processing:
          updateData['orderStatus'] = OrderProcessingStatus.processing.name;
          break;
        case OrderStatus.cancelled:
          updateData['orderStatus'] = OrderProcessingStatus.cancelled.name;
          break;
        case OrderStatus.paid:
          updateData['paymentStatus'] = PaymentStatus.paid.name;
          break;
        case OrderStatus.shipped:
        case OrderStatus.delivered:
          break;
      }
    }

    await targetRef.update(updateData);
  }

  // ---------------------------------------------------------------------------
  // LEGACY QR COMPATIBILITY
  // ---------------------------------------------------------------------------

  /// Giữ tương thích nếu luồng QR cũ vẫn gọi hàm này.
  ///
  /// Chỉ dùng cho đơn QR nằm trong Users/{userId}/Orders.
  /// COD mới không tạo ShopOrders.
  Future<void> createShopOrdersFromPaidOrder(String orderId, String userId) async {
    final legacyOrderRef = _legacyOrders(userId).doc(orderId);

    await _db.runTransaction((transaction) async {
      final orderSnapshot = await transaction.get(legacyOrderRef);

      if (!orderSnapshot.exists || orderSnapshot.data() == null) {
        throw Exception('Không tìm thấy đơn QR.');
      }

      final orderData = orderSnapshot.data()!;
      final rawItems = orderData['items'];

      if (rawItems is! List || rawItems.isEmpty) {
        throw Exception('Đơn QR không có sản phẩm.');
      }

      final groupedItems = <String, List<dynamic>>{};

      for (final rawItem in rawItems) {
        final item = Map<String, dynamic>.from(rawItem as Map);
        final shopId = (item['shopId'] ?? '').toString().trim();

        if (shopId.isEmpty) {
          throw Exception('Sản phẩm ${item['title'] ?? ''} chưa có shopId.');
        }

        groupedItems.putIfAbsent(shopId, () => []).add(item);
      }

      final shopOrderRefs = <String, DocumentReference<Map<String, dynamic>>>{};

      for (final shopId in groupedItems.keys) {
        final shopOrderId = '${orderId}_$shopId';
        shopOrderRefs[shopId] = _db.collection('ShopOrders').doc(shopOrderId);
      }

      // Đọc tất cả ShopOrders trước khi ghi.
      final existingSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};

      for (final entry in shopOrderRefs.entries) {
        existingSnapshots[entry.key] = await transaction.get(entry.value);
      }

      for (final entry in groupedItems.entries) {
        final shopId = entry.key;
        final existing = existingSnapshots[shopId]!;

        // Không tạo trùng khi listener QR nhận lại trạng thái paid.
        if (existing.exists) continue;

        transaction.set(shopOrderRefs[shopId]!, {
          ...orderData,
          'id': shopOrderRefs[shopId]!.id,
          'parentOrderId': orderId,
          'checkoutGroupId': orderId,
          'shopId': shopId,
          'items': entry.value,
          'status': OrderStatus.pending.name,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  String _getTitle(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'Đặt hàng thành công';
      case OrderStatus.confirmed:
        return 'Shop đã xác nhận';
      case OrderStatus.processing:
        return 'Đang chuẩn bị hàng';
      case OrderStatus.shipped:
        return 'Đang giao hàng';
      case OrderStatus.delivered:
        return 'Giao thành công';
      case OrderStatus.cancelled:
        return 'Đã hủy';
      case OrderStatus.paid:
        return 'Đã thanh toán';
    }
  }

  CollectionReference<Map<String, dynamic>> get _shopOrders => _db.collection('ShopOrders');

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  String _readProductType(Map<String, dynamic> data) {
    return (data['productType'] ?? data['ProductType'] ?? 'single')
        .toString()
        .replaceFirst('ProductType.', '')
        .trim()
        .toLowerCase();
  }

  String _existingKey(Map<String, dynamic> data, String currentKey, String legacyKey) {
    return data.containsKey(currentKey) ? currentKey : legacyKey;
  }

  int _readInt(dynamic value) {
    return (value as num?)?.toInt() ?? 0;
  }
}

class _ProductStockState {
  _ProductStockState({required this.reference, required this.data});

  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic> data;
  final Map<String, dynamic> updates = {};
}
