import 'package:get/get.dart';

import 'package:shop_app/data/products/product_repository.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/services/user_behavior_service.dart';
import 'package:shop_app/utils/popups/loaders.dart';

class ProductController extends GetxController {
  static ProductController get instance => Get.find<ProductController>();

  final isLoading = false.obs;

  final ProductRepository productRepository = Get.find<ProductRepository>();

  final UserBehaviorService behaviorService = UserBehaviorService();

  final RxList<ProductModel> products = <ProductModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    fetchProducts();
  }

  // ============================================================
  // ALL SELLER PRODUCTS - HOME
  // ============================================================

  Future<void> fetchProducts() async {
    try {
      isLoading.value = true;

      final result = await productRepository.getAllProducts();

      products.assignAll(result);
    } catch (e) {
      CLoaders.errorSnackBar(title: 'Có gì đó không ổn!', message: e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<ProductModel>> getAllProducts() async {
    try {
      return await productRepository.getAllProducts();
    } catch (e) {
      CLoaders.errorSnackBar(title: 'Có gì đó không ổn!', message: e.toString());

      return [];
    }
  }

  Future<ProductModel?> getProductById(String productId) async {
    try {
      return await productRepository.getProductById(productId);
    } catch (e) {
      CLoaders.errorSnackBar(title: 'Không thể mở sản phẩm', message: e.toString());

      return null;
    }
  }

  // ============================================================
  // CATEGORY PRODUCTS
  // ============================================================

  Future<List<ProductModel>> getCategoryProducts({
    required String categoryId,
    int limit = 4,
  }) async {
    try {
      return await productRepository.getProductsForCategory(categoryId: categoryId, limit: limit);
    } catch (e) {
      CLoaders.errorSnackBar(title: 'Có gì đó không ổn!', message: e.toString());

      return [];
    }
  }

  // ============================================================
  // PRODUCT TYPE
  // ============================================================

  bool isVariableProduct(ProductModel product) {
    final type = product.productType.trim().toLowerCase().replaceFirst('producttype.', '');

    return type == 'variable';
  }

  bool isSingleProduct(ProductModel product) {
    final type = product.productType.trim().toLowerCase().replaceFirst('producttype.', '');

    return type == 'single';
  }

  // ============================================================
  // PRODUCT PRICE
  // ============================================================

  num getProductPrice(ProductModel product) {
    if (isSingleProduct(product)) {
      return product.salePrice > 0 && product.salePrice < product.price
          ? product.salePrice
          : product.price;
    }

    final variations = product.productVariations ?? [];

    if (variations.isEmpty) {
      return product.salePrice > 0 && product.salePrice < product.price
          ? product.salePrice
          : product.price;
    }

    double? lowestPrice;

    for (final variation in variations) {
      final effectivePrice = variation.salePrice > 0 && variation.salePrice < variation.price
          ? variation.salePrice
          : variation.price;

      if (lowestPrice == null || effectivePrice < lowestPrice) {
        lowestPrice = effectivePrice;
      }
    }

    return lowestPrice ?? product.price;
  }

  // ============================================================
  // HIGHEST PRODUCT PRICE
  // ============================================================

  num getHighestPrice(ProductModel product) {
    if (isSingleProduct(product)) {
      return product.salePrice > 0 && product.salePrice < product.price
          ? product.salePrice
          : product.price;
    }

    final variations = product.productVariations ?? [];

    if (variations.isEmpty) {
      return product.salePrice > 0 && product.salePrice < product.price
          ? product.salePrice
          : product.price;
    }

    double highestPrice = 0;

    for (final variation in variations) {
      final effectivePrice = variation.salePrice > 0 && variation.salePrice < variation.price
          ? variation.salePrice
          : variation.price;

      if (effectivePrice > highestPrice) {
        highestPrice = effectivePrice;
      }
    }

    return highestPrice;
  }

  // ============================================================
  // SALE PERCENTAGE
  // ============================================================

  String? calculateSalePercentage(double originalPrice, double? salePrice) {
    if (originalPrice <= 0 || salePrice == null || salePrice <= 0 || salePrice >= originalPrice) {
      return null;
    }

    final percentage = ((originalPrice - salePrice) / originalPrice) * 100;

    return percentage.toStringAsFixed(0);
  }

  // ============================================================
  // STOCK STATUS
  // ============================================================

  String getProductStockStatus(int stock) {
    return stock > 0 ? 'Còn hàng' : 'Hết hàng';
  }
}
