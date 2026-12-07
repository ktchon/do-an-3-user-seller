import 'dart:async';

import 'package:get/get.dart';

import '../models/seller_order_model.dart';
import '../repositories/seller_order_repository.dart';

enum SellerOrderFilter { all, pending, confirmed, processing, readyForPickup, cancelled }

class SellerOrdersController extends GetxController {
  SellerOrdersController({required this.shopId, SellerOrderRepository? repository})
    : _repository = repository ?? SellerOrderRepository();

  final String shopId;
  final SellerOrderRepository _repository;

  final RxList<SellerOrderModel> orders = <SellerOrderModel>[].obs;

  final RxBool isLoading = true.obs;
  final RxBool hasError = false.obs;
  final RxString errorMessage = ''.obs;

  final Rx<SellerOrderFilter> selectedFilter = SellerOrderFilter.all.obs;

  StreamSubscription<List<SellerOrderModel>>? _subscription;

  @override
  void onInit() {
    super.onInit();
    loadOrders();
  }

  Future<void> loadOrders() async {
    await _subscription?.cancel();
    _subscription = null;

    if (isClosed) return;

    isLoading.value = true;
    hasError.value = false;
    errorMessage.value = '';

    try {
      _subscription = _repository
          .getOrdersStream(shopId)
          .listen(
            (items) {
              if (isClosed) return;

              orders.assignAll(items);
              isLoading.value = false;
              hasError.value = false;
              errorMessage.value = '';
            },
            onError: (Object error) {
              if (isClosed) return;

              isLoading.value = false;
              hasError.value = true;
              errorMessage.value = error.toString();
            },
          );
    } catch (error) {
      if (isClosed) return;

      isLoading.value = false;
      hasError.value = true;
      errorMessage.value = error.toString();
    }
  }

  List<SellerOrderModel> get filteredOrders {
    final filter = selectedFilter.value;

    if (filter == SellerOrderFilter.all) {
      return orders.toList();
    }

    return orders.where((order) => order.orderStatus == filter.name).toList();
  }

  int countByStatus(SellerOrderFilter filter) {
    if (filter == SellerOrderFilter.all) {
      return orders.length;
    }

    return orders.where((order) => order.orderStatus == filter.name).length;
  }

  void setFilter(SellerOrderFilter filter) {
    selectedFilter.value = filter;
  }

  Future<bool> resolveReturnedOrder(SellerOrderModel order, String decision) async {
    try {
      await _repository.resolveReturnedOrder(shopId: shopId, orderId: order.id, decision: decision);

      Get.snackbar(
        'Thành công',
        decision == 'restocked'
            ? 'Đã nhận lại hàng và cập nhật tồn kho.'
            : 'Đã xác nhận loại bỏ hàng hoàn.',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (error) {
      Get.snackbar(
        'Không thể xử lý hàng hoàn',
        error.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    }
  }

  Future<bool> updateStatus(
    SellerOrderModel order,
    String newStatus, {
    String? cancelReason,
  }) async {
    try {
      await _repository.updateOrderStatus(
        shopId: shopId,
        orderId: order.id,
        newStatus: newStatus,
        cancelReason: cancelReason,
      );

      Get.snackbar(
        'Thành công',
        'Đã cập nhật trạng thái đơn hàng.',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (error) {
      Get.snackbar(
        'Không thể cập nhật đơn hàng',
        error.toString(),
        snackPosition: SnackPosition.BOTTOM,
      );

      return false;
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    _subscription = null;
    super.onClose();
  }
}
