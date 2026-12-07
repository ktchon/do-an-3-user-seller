import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_rx/src/rx_types/rx_types.dart';
import 'package:get/get_state_manager/src/simple/get_controllers.dart';
import 'package:shop_app/common/widgets/success_screen/success_screen.dart';
import 'package:shop_app/data/orders/order_repository.dart';
import 'package:shop_app/data/repositories/authentication/authentication_repository.dart';
import 'package:shop_app/features/personalization/controllers/address_controller.dart';
import 'package:shop_app/features/customer/controllers/checkout_controller.dart';
import 'package:shop_app/features/customer/controllers/coupon/coupon_controller.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';
import 'package:shop_app/features/customer/models/order_model.dart';
import 'package:shop_app/features/customer/models/order_timeline/order_timeline_model.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/navigation_menu.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/popups/full_screen_loader.dart';
import 'package:shop_app/utils/popups/loaders.dart';

class OrderController extends GetxController {
  static OrderController get instance => Get.find();

  // Dependencies (các controller khác)

  final cartController = CartController.instance;
  final addressController = AddressController.instance;
  final checkoutController = CheckoutController.instance;
  final orderRepository = Get.put(OrderRepository());
  final couponController = CouponController.instance;

  // Danh sách đơn hàng (observable để UI tự update)

  final RxBool isLoadingOrders = true.obs;
  final RxBool hasOrderError = false.obs;
  final RxString orderErrorMessage = ''.obs;

  StreamSubscription<List<OrderModel>>? _ordersSubscription;

  final RxInt noOfOrderItems = 0.obs;
  final RxList<OrderModel> userOrders = <OrderModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    watchUserOrders();
  }

  /// Lắng nghe danh sách đơn hàng realtime.
  void watchUserOrders() {
    _ordersSubscription?.cancel();

    isLoadingOrders.value = true;
    hasOrderError.value = false;
    orderErrorMessage.value = '';

    _ordersSubscription = orderRepository.watchUserOrders().listen(
      (orders) {
        if (isClosed) return;

        userOrders.assignAll(orders);
        noOfOrderItems.value = orders.length;

        isLoadingOrders.value = false;
        hasOrderError.value = false;
        orderErrorMessage.value = '';
      },
      onError: (Object error) {
        if (isClosed) return;

        isLoadingOrders.value = false;
        hasOrderError.value = true;
        orderErrorMessage.value = error.toString();
      },
    );
  }

  /// Giữ lại phương thức cũ để không ảnh hưởng
  /// các luồng checkout đang gọi fetchUserOrders().
  Future<List<OrderModel>> fetchUserOrders() async {
    isLoadingOrders.value = true;
    hasOrderError.value = false;
    orderErrorMessage.value = '';

    try {
      final orders = await orderRepository.fetchUserOrders();

      userOrders.assignAll(orders);
      noOfOrderItems.value = orders.length;

      return orders;
    } catch (e) {
      hasOrderError.value = true;
      orderErrorMessage.value = e.toString();

      CLoaders.warningSnackBar(title: 'Có lỗi xảy ra!', message: e.toString());

      return [];
    } finally {
      isLoadingOrders.value = false;
    }
  }

  @override
  void onClose() {
    _ordersSubscription?.cancel();
    _ordersSubscription = null;
    super.onClose();
  }

  /// Xử lý đặt hàng: tạo order → lưu Firestore → xóa giỏ hàng → chuyển màn hình thành công
  Future<void> processOrder(double totalAmount) async {
    final wasBuyNow = cartController.isBuyNow.value;
    final orderItems = cartController.currentItems.toList();

    if (orderItems.isEmpty) {
      CLoaders.errorSnackBar(
        title: 'Không có sản phẩm',
        message: 'Vui lòng chọn sản phẩm cần thanh toán.',
      );
      return;
    }

    try {
      CFullScreenLoader.openLoadingDialog(
        'Đang xử lý đơn hàng của bạn...',
        'assets/logo/Loading.json',
      );

      final userId = AuthenticationRepository.instance.authUser?.uid;

      if (userId == null || userId.isEmpty) {
        throw Exception('Không tìm thấy thông tin người dùng. Vui lòng đăng nhập lại.');
      }

      // Giữ nguyên cơ chế coupon hiện tại.
      if (couponController.appliedCoupon.value != null) {
        final coupon = couponController.appliedCoupon.value!;

        final docRef = FirebaseFirestore.instance.collection('Coupons').doc(coupon.id);

        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final snapshot = await transaction.get(docRef);

          if (!snapshot.exists) {
            throw Exception('Mã giảm giá không còn tồn tại.');
          }

          final data = snapshot.data() as Map<String, dynamic>;

          final used = (data['usedCount'] as num?)?.toInt() ?? 0;
          final limit = (data['usageLimit'] as num?)?.toInt() ?? 0;

          if (used >= limit) {
            throw Exception('Mã đã hết lượt sử dụng.');
          }

          transaction.update(docRef, {'usedCount': used + 1});
        });
      }

      final now = DateTime.now();

      final order = OrderModel(
        id: UniqueKey().toString(),
        userId: userId,
        status: OrderStatus.processing,
        totalAmount: totalAmount,
        orderDate: now,
        paymentMethod: checkoutController.selectedPaymentMethod.value.name,
        address: addressController.selectedAddress.value,
        deliveryDate: now.add(const Duration(days: 3)),
        items: orderItems,
        paymentNote: '',
        couponId: couponController.appliedCoupon.value?.id,
        timeline: [
          OrderTimeline(status: OrderStatus.pending.name, title: 'Đặt hàng thành công', time: now),
        ],
      );

      // Tạo đơn và trừ tồn kho trong transaction.
      await orderRepository.saveOrder(order, userId);

      // Chỉ xóa sản phẩm sau khi lưu đơn thành công.
      await cartController.completeCheckout(orderItems, wasBuyNow: wasBuyNow);

      await fetchUserOrders();

      CFullScreenLoader.stopLoading();

      Get.off(
        () => SuccessScreen(
          buttonAdd: true,
          onPressed: () => Get.offAll(() => NavigationMenu()),
          titleButton: 'Về trang chủ',
          titleButton1: 'Xem đơn hàng',
          onPressed1: () => Get.to(() => OrderScreen()),
          width: 150,
          height: 150,
          title: 'Đặt hàng Thành Công',
          subTitle: 'Sản phẩm của bạn sẽ được giao đến nơi từ 3-5 ngày',
          animationJson: 'assets/logo/Success.json',
          check: false,
        ),
      );
    } catch (e) {
      CFullScreenLoader.stopLoading();

      CLoaders.errorSnackBar(title: 'Có lỗi xảy ra!', message: e.toString());
    }
  }

  Future<void> cancelOrder(OrderModel order, String reason) async {
    try {
      final userId = AuthenticationRepository.instance.authUser?.uid;

      if (userId == null) {
        CLoaders.errorSnackBar(title: "Lỗi", message: "Không tìm thấy người dùng");
        return;
      }

      /// CHECK TRẠNG THÁI
      final canCancel =
          order.status == OrderStatus.pending || order.status == OrderStatus.confirmed;

      if (!canCancel) {
        CLoaders.warningSnackBar(
          title: "Không thể huỷ",
          message: "Đơn hàng đã được xử lý hoặc đang giao",
        );
        return;
      }

      /// Loading
      CFullScreenLoader.openLoadingDialog("Đang huỷ đơn hàng...", "assets/logo/Loading.json");

      /// CALL REPO
      await orderRepository.cancelOrder(userId: userId, orderId: order.id, reason: reason);

      /// TRẢ LẠI COUPON (NẾU CÓ)
      if (order.couponId != null) {
        final docRef = FirebaseFirestore.instance.collection('Coupons').doc(order.couponId);

        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final snapshot = await transaction.get(docRef);

          if (!snapshot.exists) return;

          final data = snapshot.data() as Map<String, dynamic>;
          int used = data['usedCount'];

          if (used > 0) {
            transaction.update(docRef, {'usedCount': used - 1});
          }
        });
      }

      /// Update local state
      final index = userOrders.indexWhere((o) => o.id == order.id);

      if (index != -1) {
        userOrders[index] = order.copyWith(status: OrderStatus.cancelled, cancelReason: reason);
        userOrders.refresh();
      }

      CLoaders.successSnackBar(title: "Đã huỷ đơn", message: "Đơn hàng của bạn đã được huỷ");
    } catch (e) {
      CLoaders.errorSnackBar(title: "Lỗi", message: e.toString());
    } finally {
      CFullScreenLoader.stopLoading();
    }
  }

  void showCancelDialog(BuildContext context, OrderModel order) {
    final reasons = [
      "Đặt nhầm sản phẩm",
      "Muốn thay đổi sản phẩm",
      "Thời gian giao quá lâu",
      "Tìm được giá rẻ hơn",
      "Lý do khác",
    ];

    String selectedReason = reasons.first;
    final TextEditingController otherReasonController = TextEditingController();

    Get.defaultDialog(
      backgroundColor: Colors.white,
      title: "Huỷ đơn hàng",
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.8,
        child: StatefulBuilder(
          builder: (context, setState) {
            return Column(
              children: [
                const Text("Vui lòng chọn lý do huỷ đơn"),
                const SizedBox(height: 10),

                /// danh sách lý do
                ...reasons.map((reason) {
                  return RadioListTile(
                    value: reason,
                    groupValue: selectedReason,
                    onChanged: (value) {
                      setState(() {
                        selectedReason = value.toString();
                      });
                    },
                    title: Text(reason),
                  );
                }),

                /// nếu chọn lý do khác
                if (selectedReason == "Lý do khác")
                  TextField(
                    controller: otherReasonController,
                    decoration: const InputDecoration(hintText: "Nhập lý do của bạn"),
                  ),
              ],
            );
          },
        ),
      ),

      textCancel: "Không",
      textConfirm: "Huỷ đơn",
      buttonColor: Colors.red,

      onConfirm: () {
        Get.back();

        final reason = selectedReason == "Lý do khác" ? otherReasonController.text : selectedReason;

        OrderController.instance.cancelOrder(order, reason);
      },
    );
  }

  Map<String, dynamic> calculateOrderTotals(List<CartItemModel> items) {
    double calculatedTotalPrice = 0.0;
    int calculatedNoOfItems = 0;

    for (var item in items) {
      calculatedTotalPrice += item.price * item.quantity.toDouble();
      calculatedNoOfItems += item.quantity;
    }

    return {'totalPrice': calculatedTotalPrice, 'totalItems': calculatedNoOfItems};
  }

  Future<void> createPendingOrder(double amount, String paymentNote) async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy thông tin người dùng.');
    }

    final now = DateTime.now();
    final orderItems = cartController.currentItems.toList();

    if (orderItems.isEmpty) {
      throw Exception('Không có sản phẩm để tạo đơn hàng.');
    }

    if (addressController.selectedAddress.value.id.isEmpty) {
      throw Exception('Vui lòng chọn địa chỉ giao hàng.');
    }

    final wasBuyNow = cartController.isBuyNow.value;

    final order = OrderModel(
      id: paymentNote,
      userId: userId,
      status: OrderStatus.pending,
      totalAmount: amount,
      orderDate: now,
      paymentMethod: 'bank_transfer',
      paymentNote: paymentNote,
      address: addressController.selectedAddress.value,
      deliveryDate: now.add(const Duration(days: 3)),
      items: orderItems,
      couponId: couponController.appliedCoupon.value?.id,
      timeline: [
        OrderTimeline(status: OrderStatus.pending.name, title: 'Chờ thanh toán', time: now),
      ],
    );

    // Lưu đơn trước.
    await orderRepository.saveOrder(order, userId, createShopOrders: false);

    // Lưu mapping sau khi đơn được tạo thành công.
    await FirebaseFirestore.instance.collection('OrderIds').doc(paymentNote).set({
      'userId': userId,
      'orderId': paymentNote,
      'createdAt': FieldValue.serverTimestamp(),
      'totalAmount': amount,
    });
  }

  /// Tạo đơn hàng Seller sau khi QR được xác nhận thanh toán.
  Future<void> createShopOrdersForPaidOrder(String orderId) async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy thông tin người dùng.');
    }

    await orderRepository.createShopOrdersFromPaidOrder(userId, orderId);
  }

  Future<void> cancelPendingOrder(String paymentNote) async {
    final userId = AuthenticationRepository.instance.authUser?.uid;

    if (userId == null || userId.isEmpty) {
      throw Exception('Không tìm thấy người dùng.');
    }

    final db = FirebaseFirestore.instance;

    await db.runTransaction((transaction) async {
      final orderRef = db.collection('Users').doc(userId).collection('Orders').doc(paymentNote);

      final orderSnap = await transaction.get(orderRef);

      if (!orderSnap.exists) {
        return;
      }

      final orderData = orderSnap.data();

      if (orderData == null) {
        throw Exception('Dữ liệu đơn hàng không hợp lệ.');
      }

      final status = (orderData['status'] ?? '').toString().toLowerCase();

      // Chỉ được hoàn tồn kho khi đơn vẫn đang chờ thanh toán.
      if (status != 'pending') {
        throw Exception('Đơn hàng không còn ở trạng thái chờ thanh toán.');
      }

      final List items = orderData['items'] ?? [];

      // Đọc toàn bộ sản phẩm trước khi ghi.
      final productSnapshots = <DocumentSnapshot>[];

      for (final item in items) {
        final productId = item['productId']?.toString();

        if (productId == null || productId.isEmpty) {
          throw Exception('Thông tin sản phẩm trong đơn không hợp lệ.');
        }

        final productRef = db.collection('Products').doc(productId);
        final productSnap = await transaction.get(productRef);

        productSnapshots.add(productSnap);
      }

      // Hoàn tồn kho và số lượng đã bán.
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        final productSnap = productSnapshots[i];

        if (!productSnap.exists) continue;

        final productData = productSnap.data() as Map<String, dynamic>;

        final quantity = (item['quantity'] as num?)?.toInt() ?? 0;

        if (quantity <= 0) continue;

        final variationId = item['variationId']?.toString() ?? '';

        final stockKey = productData.containsKey('stock') ? 'stock' : 'Stock';

        final soldKey = productData.containsKey('sold') ? 'sold' : 'Sold';

        final rawProductType =
            (productData['productType'] ?? productData['ProductType'] ?? 'single').toString();

        final productType = rawProductType.replaceFirst('ProductType.', '').toLowerCase();

        if (productType != 'variable' || variationId.isEmpty) {
          transaction.update(productSnap.reference, {
            stockKey: FieldValue.increment(quantity),
            soldKey: FieldValue.increment(-quantity),
          });
        } else {
          final variationsKey = productData.containsKey('productVariations')
              ? 'productVariations'
              : 'ProductVariations';

          final variations = List<Map<String, dynamic>>.from(productData[variationsKey] ?? []);

          final index = variations.indexWhere((variation) {
            final id = (variation['Id'] ?? variation['id'] ?? '').toString();
            return id == variationId;
          });

          if (index == -1) {
            throw Exception('Không tìm thấy biến thể khi hoàn tồn kho.');
          }

          final variation = variations[index];

          final variationStockKey = variation.containsKey('stock') ? 'stock' : 'Stock';

          final variationSoldKey = variation.containsKey('sold') ? 'sold' : 'Sold';

          variations[index] = {
            ...variation,
            variationStockKey: FieldValue.increment(quantity),
            variationSoldKey: FieldValue.increment(-quantity),
          };

          transaction.update(productSnap.reference, {
            variationsKey: variations,
            soldKey: FieldValue.increment(-quantity),
          });
        }
      }

      // Xóa đơn sau khi hoàn tồn kho.
      transaction.delete(orderRef);
    });

    // Xóa mapping sau khi transaction thành công.
    await db.collection('OrderIds').doc(paymentNote).delete();

    userOrders.removeWhere((order) => order.id == paymentNote);
    userOrders.refresh();
  }
}
