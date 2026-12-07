import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/shipper_order_model.dart';

class ShipperOrderRepository {
  ShipperOrderRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _orders => _firestore.collection('Orders');

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('Notifications');

  Future<void> _verifySession() async {
    if (_auth.currentUser == null) {
      throw Exception('Bạn cần đăng nhập để sử dụng chức năng Shipper.');
    }
  }

  // ============================================================
  // ORDERS STREAM
  // ============================================================

  Stream<List<ShipperOrderModel>> getOrdersStream() async* {
    await _verifySession();

    yield* _orders.where('orderStatus', isEqualTo: 'readyForPickup').snapshots().map((snapshot) {
      final orders = snapshot.docs.map(ShipperOrderModel.fromSnapshot).where((order) {
        return !const ['delivered', 'returned'].contains(order.shippingStatus);
      }).toList();

      orders.sort((a, b) => b.orderDate.compareTo(a.orderDate));

      return orders;
    });
  }

  // ============================================================
  // STATUS TRANSITIONS
  // ============================================================

  bool _canTransition(String current, String next) {
    switch (current) {
      case 'awaitingPickup':
        return next == 'pickedUp';

      case 'pickedUp':
        return next == 'inTransit';

      case 'inTransit':
        return next == 'outForDelivery';

      case 'outForDelivery':
        return next == 'delivered' || next == 'deliveryFailed' || next == 'customerRefused';

      case 'deliveryFailed':
        return next == 'outForDelivery' || next == 'returning';

      case 'customerRefused':
        return next == 'returning';

      case 'returning':
        return next == 'returned';

      default:
        return false;
    }
  }

  String _statusTitle(String status) {
    switch (status) {
      case 'pickedUp':
        return 'Shipper đã nhận hàng từ cửa hàng';

      case 'inTransit':
        return 'Đơn hàng đang được vận chuyển';

      case 'outForDelivery':
        return 'Shipper đang giao hàng đến khách hàng';

      case 'delivered':
        return 'Đơn hàng đã được giao thành công';

      case 'deliveryFailed':
        return 'Giao hàng không thành công';

      case 'customerRefused':
        return 'Khách hàng từ chối nhận hàng';

      case 'returning':
        return 'Shipper đang hoàn hàng về cửa hàng';

      case 'returned':
        return 'Hàng đã được hoàn về cửa hàng';

      default:
        return 'Đơn hàng đang chờ Shipper nhận';
    }
  }

  Map<String, String> _notificationContent(String status) {
    switch (status) {
      case 'pickedUp':
        return {
          'subtype': 'shipping',
          'title': 'Đơn hàng đã được lấy',
          'body': 'Shipper đã nhận đơn hàng từ cửa hàng.',
        };

      case 'inTransit':
        return {
          'subtype': 'shipping',
          'title': 'Đơn hàng đang vận chuyển',
          'body': 'Đơn hàng của bạn đang trên đường vận chuyển.',
        };

      case 'outForDelivery':
        return {
          'subtype': 'shipping',
          'title': 'Đơn hàng đang được giao',
          'body': 'Shipper đang giao đơn hàng đến địa chỉ của bạn.',
        };

      case 'delivered':
        return {
          'subtype': 'delivered',
          'title': 'Giao hàng thành công',
          'body': 'Đơn hàng của bạn đã được giao thành công.',
        };

      case 'deliveryFailed':
        return {
          'subtype': 'delivery_failed',
          'title': 'Giao hàng không thành công',
          'body': 'Shipper chưa thể giao đơn hàng. Vui lòng xem chi tiết đơn hàng.',
        };

      case 'customerRefused':
        return {
          'subtype': 'customer_refused',
          'title': 'Khách hàng từ chối nhận hàng',
          'body': 'Đơn hàng đang được xử lý theo quy trình hoàn hàng.',
        };

      case 'returning':
        return {
          'subtype': 'returning',
          'title': 'Đơn hàng đang được hoàn về',
          'body': 'Shipper đang vận chuyển hàng trở lại cửa hàng.',
        };

      case 'returned':
        return {
          'subtype': 'returned',
          'title': 'Đơn hàng đã hoàn về cửa hàng',
          'body': 'Cửa hàng đã nhận lại đơn hàng từ Shipper.',
        };

      default:
        return {
          'subtype': 'shipping',
          'title': 'Cập nhật vận chuyển',
          'body': 'Trạng thái vận chuyển đơn hàng vừa được cập nhật.',
        };
    }
  }

  // ============================================================
  // UPDATE SHIPPING STATUS
  // ============================================================

  Future<void> updateShippingStatus({
    required String orderId,
    required String newStatus,
    String? reason,
  }) async {
    await _verifySession();

    const validStatuses = {
      'pickedUp',
      'inTransit',
      'outForDelivery',
      'delivered',
      'deliveryFailed',
      'customerRefused',
      'returning',
      'returned',
    };

    if (!validStatuses.contains(newStatus)) {
      throw Exception('Trạng thái vận chuyển không hợp lệ.');
    }

    final normalizedReason = reason?.trim() ?? '';

    if ((newStatus == 'deliveryFailed' || newStatus == 'customerRefused') &&
        normalizedReason.isEmpty) {
      throw Exception('Vui lòng nhập lý do.');
    }

    final orderRef = _orders.doc(orderId);

    final notificationRef = _notifications.doc('${orderId}_shipping_$newStatus');

    await _firestore.runTransaction((transaction) async {
      // --------------------------------------------------------
      // READ PHASE
      // --------------------------------------------------------

      final orderSnapshot = await transaction.get(orderRef);

      if (!orderSnapshot.exists) {
        throw Exception('Đơn hàng không tồn tại.');
      }

      final data = orderSnapshot.data();

      if (data == null) {
        throw Exception('Dữ liệu đơn hàng không hợp lệ.');
      }

      final orderStatus = (data['orderStatus'] ?? data['status'] ?? '').toString().trim();

      if (orderStatus != 'readyForPickup') {
        throw Exception('Đơn hàng chưa được Seller chuẩn bị xong hoặc không còn khả dụng.');
      }

      final currentShippingStatus = (data['shippingStatus'] ?? 'awaitingPickup').toString().trim();

      if (!_canTransition(currentShippingStatus, newStatus)) {
        throw Exception(
          'Không thể chuyển trạng thái từ '
          '$currentShippingStatus sang $newStatus.',
        );
      }

      final notificationSnapshot = await transaction.get(notificationRef);

      final timeline = List<Map<String, dynamic>>.from(
        (data['timeline'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)),
      );

      final now = Timestamp.now();

      timeline.add({
        'status': newStatus,
        'type': 'shipping',
        'shippingStatus': newStatus,
        'title': _statusTitle(newStatus),
        'time': now,
        if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      });

      final paymentMethod = (data['paymentMethod'] ?? '').toString().trim().toUpperCase();

      final userId = (data['userId'] ?? '').toString();

      if (userId.isEmpty) {
        throw Exception('Không tìm thấy thông tin khách hàng.');
      }

      // --------------------------------------------------------
      // WRITE PHASE
      // --------------------------------------------------------

      transaction.update(orderRef, {
        'shippingStatus': newStatus,
        'timeline': timeline,
        'updatedAt': FieldValue.serverTimestamp(),

        if (newStatus == 'delivered' && paymentMethod == 'COD') 'paymentStatus': 'paid',

        if (newStatus == 'delivered') 'deliveredAt': FieldValue.serverTimestamp(),

        if (newStatus == 'deliveryFailed') 'deliveryFailureReason': normalizedReason,

        if (newStatus == 'customerRefused') 'customerRefusalReason': normalizedReason,

        if (newStatus == 'returned') ...{
          'returnedAt': FieldValue.serverTimestamp(),
          'returnStatus': 'pending',
          'returnDecisionAt': null,
          'returnDecisionBy': null,
        },
      });

      if (!notificationSnapshot.exists) {
        final content = _notificationContent(newStatus);

        transaction.set(notificationRef, {
          'userId': userId,
          'type': 'order',
          'subtype': content['subtype'],
          'title': content['title'],
          'body': content['body'],
          'image': null,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'data': {'orderId': orderId, 'shippingStatus': newStatus},
        });
      }
    });
  }
}
