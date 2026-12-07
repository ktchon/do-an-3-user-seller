import 'package:get/get.dart';

import 'package:shop_app/data/shop_info/shop_repository.dart';
import 'package:shop_app/features/customer/models/shop_info/customer_shop_model.dart';
import 'package:shop_app/features/customer/models/shop_info/shop_statistics_model.dart';
import 'package:shop_app/features/customer/models/product_model.dart';

class ShopInformationController extends GetxController {
  ShopInformationController({required this.shopId, ShopRepository? repository})
    : _repository = repository ?? ShopRepository();

  final String shopId;
  final ShopRepository _repository;

  final isLoading = false.obs;
  final errorMessage = ''.obs;

  final shop = Rxn<CustomerShopModel>();
  final statistics = Rxn<ShopStatisticsModel>();

  final bestSellingProducts = <ProductModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    loadShopInformation();
  }

  Future<void> loadShopInformation() async {
    if (isLoading.value) return;

    if (shopId.trim().isEmpty) {
      errorMessage.value = 'Không tìm thấy thông tin cửa hàng.';
      return;
    }

    isLoading.value = true;
    errorMessage.value = '';

    try {
      final result = await _repository.getShopInformation(shopId);

      shop.value = result.shop;
      statistics.value = result.statistics;

      bestSellingProducts.assignAll(result.bestSellingProducts);
    } catch (e) {
      errorMessage.value = e
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Invalid argument(s): ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshShopInformation() async {
    await loadShopInformation();
  }
}
