import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/product_variation_model.dart';
import 'package:shop_app/utils/helpers/emulator_helper.dart';

class ImagesController extends GetxController {
  static ImagesController get instance => Get.find();

  final RxString selectedProductImage = ''.obs;

  String? _loadedProductId;

  /// Reset ảnh đang chọn.
  void reset() {
    selectedProductImage.value = '';
    _loadedProductId = null;
  }

  /// Khởi tạo gallery một lần cho mỗi sản phẩm.
  ///
  /// ProductImageSilder có thể gọi hàm này sau nhiều lần build,
  /// nhưng không được ghi đè ảnh biến thể mà khách hàng đã chọn.
  void loadProductImages(ProductModel product) {
    if (_loadedProductId == product.id) return;

    _loadedProductId = product.id;
    selectProductFallbackImage(product);
  }

  /// Ảnh fallback khi chưa chọn biến thể hoặc biến thể không có ảnh.
  void selectProductFallbackImage(ProductModel product) {
    if (product.thumbnail.trim().isNotEmpty) {
      selectedProductImage.value = product.thumbnail;
      return;
    }

    final firstImage = product.images.where((image) => image.trim().isNotEmpty).firstOrNull;

    selectedProductImage.value = firstImage ?? '';
  }

  /// Chọn ảnh theo biến thể.
  /// Nếu biến thể không có ảnh riêng, dùng ảnh sản phẩm.
  void selectVariationImage(ProductModel product, ProductVariationModel variation) {
    final variationImage = variation.image.trim();

    if (variationImage.isNotEmpty) {
      selectedProductImage.value = variationImage;
    } else {
      selectProductFallbackImage(product);
    }
  }

  /// Lấy danh sách ảnh gallery, loại bỏ URL rỗng và trùng lặp.
  List<String> getAllProductImages(ProductModel product) {
    final imageSet = <String>{};

    void addImage(String? image) {
      final value = image?.trim() ?? '';

      if (value.isNotEmpty) {
        imageSet.add(value);
      }
    }

    addImage(product.thumbnail);

    for (final image in product.images) {
      addImage(image);
    }

    for (final variation in product.productVariations ?? []) {
      addImage(variation.image);
    }

    return imageSet.toList();
  }

  void showEnlargedImage(String image) {
    if (image.trim().isEmpty) return;

    final fixedImageUrl = fixEmulatorImageUrl(image);

    Get.to(
      () => Dialog.fullscreen(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: CachedNetworkImage(imageUrl: fixedImageUrl, fit: BoxFit.contain),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: 150,
              child: OutlinedButton(onPressed: () => Get.back(), child: const Text('Đóng')),
            ),
          ],
        ),
      ),
      fullscreenDialog: true,
      transition: Transition.zoom,
    );
  }
}
