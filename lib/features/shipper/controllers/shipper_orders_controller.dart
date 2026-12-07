import 'dart:async';

import 'package:get/get.dart';

import '../models/shipper_order_model.dart';
import '../repositories/shipper_order_repository.dart';

class ShipperOrdersController extends GetxController {
  ShipperOrdersController({ShipperOrderRepository? repository})
    : _repository = repository ?? ShipperOrderRepository();

  final ShipperOrderRepository _repository;

  final RxList<ShipperOrderModel> orders = <ShipperOrderModel>[].obs;

  final RxBool isLoading = true.obs;
  final RxBool hasError = false.obs;
  final RxString errorMessage = ''.obs;

  StreamSubscription<List<ShipperOrderModel>>? _subscription;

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
      _subscription = _repository.getOrdersStream().listen(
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

  Future<bool> updateShippingStatus({
    required ShipperOrderModel order,
    required String newStatus,
    String? reason,
  }) async {
    try {
      await _repository.updateShippingStatus(
        orderId: order.id,
        newStatus: newStatus,
        reason: reason,
      );

      Get.snackbar(
        'Thành công',
        'Đã cập nhật trạng thái vận chuyển.',
        snackPosition: SnackPosition.BOTTOM,
      );

      return true;
    } catch (error) {
      Get.snackbar('Không thể cập nhật', error.toString(), snackPosition: SnackPosition.BOTTOM);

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
