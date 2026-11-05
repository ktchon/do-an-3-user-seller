import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/repositories/authentication/authentication_repository.dart';
import 'package:shop_app/features/shop/models/order_model.dart';
import 'package:shop_app/utils/constants/enums.dart';

class OrderRepository extends GetxController {
  static OrderRepository get instance => Get.find();

  // Firebase instance
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Lấy tất cả đơn hàng của người dùng hiện tại
  Future<List<OrderModel>> fetchUserOrders() async {
    try {
      final userId = AuthenticationRepository.instance.authUser?.uid;

      if (userId == null || userId.isEmpty) {
        throw 'Không tìm thấy thông tin người dùng. Vui lòng thử lại sau vài phút.';
      }

      final result = await _db.collection('Users').doc(userId).collection('Orders').get();

      // Chuyển đổi từng document thành OrderModel
      return result.docs.map((doc) => OrderModel.fromSnapshot(doc)).toList();
    } catch (e) {
      // Có thể log lỗi chi tiết ở đây: print(e);
      throw 'Có lỗi xảy ra khi lấy thông tin đơn hàng. Vui lòng thử lại sau.';
    }
  }

  // SAVE ORDER

  Future<void> saveOrder(OrderModel order, String userId) async {
    if (userId.isEmpty) {
      throw Exception('User ID không hợp lệ');
    }

    if (order.items.isEmpty) {
      throw Exception('Đơn hàng không có sản phẩm.');
    }

    await _db.runTransaction((transaction) async {
      final productRefs = order.items
          .map((item) => _db.collection('Products').doc(item.productId))
          .toList();

      // Đọc toàn bộ sản phẩm trước khi ghi.
      final productSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];

      for (final ref in productRefs) {
        final snapshot = await transaction.get(ref);
        productSnapshots.add(snapshot);
      }

      // Kiểm tra và chuẩn bị dữ liệu tồn kho.
      final updates = <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};

      for (int i = 0; i < order.items.length; i++) {
        final item = order.items[i];
        final productSnapshot = productSnapshots[i];

        if (!productSnapshot.exists) {
          throw Exception('Sản phẩm không tồn tại: ${item.productId}');
        }

        final productData = productSnapshot.data();

        if (productData == null) {
          throw Exception('Dữ liệu sản phẩm không hợp lệ: ${item.productId}');
        }

        dynamic readField(String currentKey, String legacyKey) {
          if (productData.containsKey(currentKey)) {
            return productData[currentKey];
          }
          return productData[legacyKey];
        }

        final rawProductType = readField('productType', 'ProductType')?.toString() ?? 'single';

        final productType = rawProductType.replaceFirst('ProductType.', '').trim().toLowerCase();

        final isVariable = productType == 'variable';

        final stockKey = productData.containsKey('stock') ? 'stock' : 'Stock';
        final soldKey = productData.containsKey('sold') ? 'sold' : 'Sold';

        final updateData = updates.putIfAbsent(
          productSnapshot.reference,
          () => <String, dynamic>{},
        );

        if (!isVariable) {
          // Sản phẩm đơn.
          final currentStock = (productData[stockKey] as num?)?.toInt() ?? 0;

          // Nếu cùng sản phẩm xuất hiện nhiều lần trong đơn,
          // phải tính cả số lượng đã được xử lý trước đó.
          final alreadyReserved = (updateData['_reservedStock'] as int?) ?? 0;

          final remainingStock = currentStock - alreadyReserved;

          if (remainingStock < item.quantity) {
            throw Exception('Sản phẩm ${item.title} không đủ tồn kho.');
          }

          updateData['_reservedStock'] = alreadyReserved + item.quantity;
        } else {
          // Sản phẩm có biến thể.
          final variationsKey = productData.containsKey('productVariations')
              ? 'productVariations'
              : 'ProductVariations';

          final rawVariations = productData[variationsKey];

          if (rawVariations is! List) {
            throw Exception('Danh sách biến thể không hợp lệ.');
          }

          final variations = rawVariations
              .map((variation) => Map<String, dynamic>.from(variation as Map))
              .toList();

          final variationIndex = variations.indexWhere((variation) {
            final id = (variation['Id'] ?? variation['id'] ?? '').toString();
            return id == item.variationId;
          });

          if (variationIndex == -1) {
            throw Exception('Không tìm thấy biến thể của sản phẩm ${item.title}.');
          }

          final variation = variations[variationIndex];

          final variationStockKey = variation.containsKey('stock') ? 'stock' : 'Stock';

          final variationSoldKey = variation.containsKey('sold') ? 'sold' : 'Sold';

          final currentStock = (variation[variationStockKey] as num?)?.toInt() ?? 0;

          if (currentStock < item.quantity) {
            throw Exception('Biến thể của sản phẩm ${item.title} không đủ tồn kho.');
          }

          variations[variationIndex] = {
            ...variation,
            variationStockKey: currentStock - item.quantity,
            variationSoldKey: ((variation[variationSoldKey] as num?)?.toInt() ?? 0) + item.quantity,
          };

          updateData[variationsKey] = variations;
        }

        // Tăng Sold tổng của sản phẩm.
        final alreadySold = (updateData['_reservedSold'] as int?) ?? 0;

        updateData['_reservedSold'] = alreadySold + item.quantity;

        updateData['_soldKey'] = soldKey;
        updateData['_stockKey'] = stockKey;
      }

      // Ghi dữ liệu tồn kho.
      for (final entry in updates.entries) {
        final data = Map<String, dynamic>.from(entry.value);

        final reservedStock = data.remove('_reservedStock') as int?;
        final reservedSold = data.remove('_reservedSold') as int?;

        final stockKey = data.remove('_stockKey') as String?;
        final soldKey = data.remove('_soldKey') as String?;

        // Nếu là sản phẩm đơn, cập nhật tồn kho.
        if (reservedStock != null && stockKey != null) {
          final productData = productSnapshots
              .firstWhere((snapshot) => snapshot.reference == entry.key)
              .data()!;

          final currentStock = (productData[stockKey] as num?)?.toInt() ?? 0;

          data[stockKey] = currentStock - reservedStock;
        }

        if (reservedSold != null && soldKey != null) {
          final productData = productSnapshots
              .firstWhere((snapshot) => snapshot.reference == entry.key)
              .data()!;

          final currentSold = (productData[soldKey] as num?)?.toInt() ?? 0;

          data[soldKey] = currentSold + reservedSold;
        }

        transaction.update(entry.key, data);
      }

      // Lưu đơn hàng trong cùng transaction.
      final orderRef = _db.collection('Users').doc(userId).collection('Orders').doc(order.id);

      transaction.set(orderRef, {
        ...order.toJson(),
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'pending',
      });
    });
  }

  Future<void> cancelOrder({
    required String userId,
    required String orderId,
    required String reason,
  }) async {
    try {
      await _db.runTransaction((transaction) async {
        /// 🔥 1. Lấy order
        final orderRef = _db.collection('Users').doc(userId).collection('Orders').doc(orderId);

        final orderSnap = await transaction.get(orderRef);

        if (!orderSnap.exists) {
          throw Exception("Đơn hàng không tồn tại");
        }

        final orderData = orderSnap.data();
        if (orderData == null) {
          throw Exception("Dữ liệu đơn hàng lỗi");
        }

        /// tránh huỷ 2 lần
        if (orderData['status'] == 'cancelled') {
          throw Exception("Đơn đã được huỷ trước đó");
        }

        final List items = orderData['items'] ?? [];

        /// HOÀN LẠI STOCK
        for (final item in items) {
          final productId = item['productId'];
          final variationId = item['variationId'];
          final quantity = item['quantity'];

          final productRef = _db.collection('Products').doc(productId);
          final productSnap = await transaction.get(productRef);

          if (!productSnap.exists) continue;

          final productData = productSnap.data();
          if (productData == null) continue;

          /// ===== PRODUCT THƯỜNG =====
          if (variationId == null || variationId == '') {
            transaction.update(productRef, {
              'Stock': FieldValue.increment(quantity),
              'Sold': FieldValue.increment(-quantity),
            });
          }
          /// ===== VARIATION (ARRAY) =====
          else {
            final List variations = (productData['ProductVariations'] ?? []) as List;

            final updatedVariations = variations.map((v) {
              if (v['Id'] == variationId) {
                return {
                  ...v,
                  'Stock': (v['Stock'] ?? 0) + quantity,
                  'Sold': (v['Sold'] ?? 0) - quantity,
                };
              }
              return v;
            }).toList();

            transaction.update(productRef, {'ProductVariations': updatedVariations});
          }
        }

        /// 🔥 3. UPDATE ORDER
        transaction.update(orderRef, {
          'status': 'cancelled',
          'cancelReason': reason,
          'cancelledAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw Exception("Huỷ đơn thất bại: $e");
    }
  }

  Stream<OrderModel> trackOrder(String orderId) {
    final userId = AuthenticationRepository.instance.authUser!.uid;

    return _db
        .collection('Users')
        .doc(userId)
        .collection('Orders')
        .doc(orderId)
        .snapshots()
        .map((doc) => OrderModel.fromSnapshot(doc));
  }

  // Cập nhật đơn hàng
  Future<void> updateStatus(String orderId, OrderStatus status) async {
    final userId = AuthenticationRepository.instance.authUser!.uid;

    final doc = _db.collection('Users').doc(userId).collection('Orders').doc(orderId);

    await doc.update({
      'status': status.name,
      'timeline': FieldValue.arrayUnion([
        {"status": status.name, "title": _getTitle(status), "time": FieldValue.serverTimestamp()},
      ]),
    });
  }

  String _getTitle(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return "Đặt hàng thành công";
      case OrderStatus.confirmed:
        return "Shop đã xác nhận";
      case OrderStatus.processing:
        return "Đang chuẩn bị hàng";
      case OrderStatus.shipped:
        return "Đang giao hàng";
      case OrderStatus.delivered:
        return "Giao thành công";
      case OrderStatus.cancelled:
        return "Đã huỷ";
      case OrderStatus.paid:
        return "Đã thanh toán";
    }
  }
}
