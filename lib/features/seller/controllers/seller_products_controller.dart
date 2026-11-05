import 'dart:async';

import 'package:get/get.dart';

import '../models/seller_product_model.dart';
import '../repositories/seller_product_repository.dart';

enum SellerProductFilter { all, pending, approved, rejected, active, inactive }

class SellerProductsController extends GetxController {
  SellerProductsController({required this.shopId, SellerProductRepository? repository})
    : _repository = repository ?? SellerProductRepository();

  final String shopId;
  final SellerProductRepository _repository;

  final RxList<SellerProductModel> products = <SellerProductModel>[].obs;

  final RxBool isLoading = true.obs;
  final RxBool hasError = false.obs;
  final RxString errorMessage = ''.obs;
  final RxString searchQuery = ''.obs;

  final Rx<SellerProductFilter> selectedFilter = SellerProductFilter.all.obs;

  StreamSubscription<List<SellerProductModel>>? _subscription;

  @override
  void onInit() {
    super.onInit();
    loadProducts();
  }

  void loadProducts() {
    _subscription?.cancel();

    isLoading.value = true;
    hasError.value = false;
    errorMessage.value = '';

    _subscription = _repository
        .getProductsStream(shopId)
        .listen(
          (items) {
            products.assignAll(items);
            isLoading.value = false;
            hasError.value = false;
            errorMessage.value = '';
          },
          onError: (Object error) {
            isLoading.value = false;
            hasError.value = true;
            errorMessage.value = 'Không thể tải danh sách sản phẩm.';
          },
        );
  }

  List<SellerProductModel> get filteredProducts {
    final query = searchQuery.value.trim().toLowerCase();

    return products.where((product) {
      final matchesQuery =
          query.isEmpty ||
          product.title.toLowerCase().contains(query) ||
          product.sku.toLowerCase().contains(query);

      if (!matchesQuery) return false;

      switch (selectedFilter.value) {
        case SellerProductFilter.all:
          return true;

        case SellerProductFilter.pending:
          return product.approvalStatus == 'PENDING';

        case SellerProductFilter.approved:
          return product.approvalStatus == 'APPROVED';

        case SellerProductFilter.rejected:
          return product.approvalStatus == 'REJECTED';

        case SellerProductFilter.active:
          return product.approvalStatus == 'APPROVED' && product.isActive;

        case SellerProductFilter.inactive:
          return !product.isActive;
      }
    }).toList();
  }

  int get totalProducts => products.length;

  int get pendingCount => products.where((p) => p.approvalStatus == 'PENDING').length;

  int get approvedCount => products.where((p) => p.approvalStatus == 'APPROVED').length;

  int get rejectedCount => products.where((p) => p.approvalStatus == 'REJECTED').length;

  void setSearchQuery(String value) {
    searchQuery.value = value;
  }

  void setFilter(SellerProductFilter filter) {
    selectedFilter.value = filter;
  }

  Future<void> setProductActive(SellerProductModel product, {required bool isActive}) async {
    try {
      await _repository.setProductActive(productId: product.id, shopId: shopId, isActive: isActive);

      Get.snackbar('Thành công', isActive ? 'Đã kích hoạt sản phẩm.' : 'Đã ngừng bán sản phẩm.');
    } catch (error) {
      Get.snackbar('Không thể cập nhật', error.toString().replaceFirst('Bad state: ', ''));
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }
}
