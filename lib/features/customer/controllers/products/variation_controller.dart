import 'package:get/get.dart';

import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/controllers/products/image_controller.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/product_variation_model.dart';

class VariationController extends GetxController {
  static VariationController get instance => Get.find<VariationController>();

  final RxMap<String, dynamic> selectedAttributes = <String, dynamic>{}.obs;
  final RxString variationStockStatus = ''.obs;
  final Rx<ProductVariationModel> selectedVariation = ProductVariationModel.empty().obs;

  String? _currentProductId;

  /// Chỉ khởi tạo trạng thái khi thực sự chuyển sang sản phẩm khác.
  /// Có thể gọi nhiều lần trong build mà không làm mất lựa chọn.
  void initializeForProduct(ProductModel product) {
    if (_currentProductId == product.id) return;

    resetSelectedAttributes(product: product);
  }

  /// Chọn hoặc thay đổi một thuộc tính.
  void onAttributeSelected(ProductModel product, String attributeName, String attributeValue) {
    initializeForProduct(product);

    final variations = product.productVariations ?? [];

    final availableValues = getAttributesAvailabilityInVariation(variations, attributeName);

    if (availableValues == null || !availableValues.contains(attributeValue)) {
      return;
    }

    // Ghi nhận lựa chọn mới.
    selectedAttributes[attributeName] = attributeValue;

    // Loại bỏ những thuộc tính cũ không còn tương thích với lựa chọn mới.
    _removeIncompatibleSelections(product, changedAttributeName: attributeName);

    _updateSelectedVariation(product);
  }

  /// Bỏ chọn một thuộc tính khi người dùng nhấn lại chip đang chọn.
  void onAttributeDeselected(ProductModel product, String attributeName) {
    initializeForProduct(product);

    selectedAttributes.remove(attributeName);
    _removeIncompatibleSelections(product);
    _updateSelectedVariation(product);
  }

  /// Giữ lại các lựa chọn tạo thành ít nhất một biến thể còn hàng.
  ///
  /// Thuộc tính vừa thay đổi được ưu tiên giữ lại. Các thuộc tính cũ
  /// không tương thích sẽ bị loại bỏ để tránh giữ tổ hợp không hợp lệ.
  void _removeIncompatibleSelections(ProductModel product, {String? changedAttributeName}) {
    final variations = product.productVariations ?? [];

    if (selectedAttributes.isEmpty) return;

    final keysToCheck = selectedAttributes.keys
        .where((key) => key != changedAttributeName)
        .toList();

    for (final key in keysToCheck) {
      if (!_hasAvailableVariationMatching(variations, selectedAttributes)) {
        selectedAttributes.remove(key);
      }
    }

    // Trường hợp lựa chọn mới không tạo được biến thể nào,
    // không giữ lại các thuộc tính cũ gây hiểu nhầm.
    if (!_hasAvailableVariationMatching(variations, selectedAttributes)) {
      selectedAttributes.clear();
    }
  }

  bool _hasAvailableVariationMatching(
    List<ProductVariationModel> variations,
    Map<String, dynamic> attributes,
  ) {
    if (attributes.isEmpty) return true;

    return variations.any((variation) {
      if (variation.stock <= 0) return false;

      return attributes.entries.every((entry) {
        return variation.attributeValues[entry.key] == entry.value;
      });
    });
  }

  /// Cập nhật biến thể, giá, tồn kho, ảnh và số lượng giỏ hàng.
  void _updateSelectedVariation(ProductModel product) {
    final variation = _findExactVariation(product, Map<String, dynamic>.from(selectedAttributes));

    selectedVariation.value = variation ?? ProductVariationModel.empty();

    final imagesController = _getImagesController(product.id);

    if (variation != null) {
      variationStockStatus.value = variation.stock > 0 ? 'Còn hàng' : 'Hết hàng';

      // Có ảnh riêng thì dùng ảnh biến thể.
      // Không có thì quay về ảnh đại diện của sản phẩm.
      imagesController?.selectVariationImage(product, variation);

      if (Get.isRegistered<CartController>()) {
        final cartController = CartController.instance;

        cartController.productQuantityInCart.value = cartController.getVariationQuantityInCart(
          product.id,
          variation.id,
        );
      }
    } else {
      variationStockStatus.value = '';

      // Không để ảnh của biến thể trước tiếp tục hiển thị.
      imagesController?.selectProductFallbackImage(product);

      if (Get.isRegistered<CartController>()) {
        CartController.instance.productQuantityInCart.value = 0;
      }
    }
  }

  ImagesController? _getImagesController(String productId) {
    if (!Get.isRegistered<ImagesController>(tag: productId)) {
      return null;
    }

    return Get.find<ImagesController>(tag: productId);
  }

  /// Chỉ trả về biến thể khi đã chọn đủ tất cả thuộc tính.
  ProductVariationModel? _findExactVariation(
    ProductModel product,
    Map<String, dynamic> attributes,
  ) {
    final productAttributes = product.productAttributes ?? [];
    final variations = product.productVariations ?? [];

    if (productAttributes.isEmpty || attributes.length != productAttributes.length) {
      return null;
    }

    final requiredAttributeNames = productAttributes
        .map((attribute) => attribute.name ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();

    if (requiredAttributeNames.length != attributes.length ||
        !requiredAttributeNames.every(attributes.containsKey)) {
      return null;
    }

    for (final variation in variations) {
      if (_isSameAttributeValues(variation.attributeValues, attributes)) {
        return variation;
      }
    }

    return null;
  }

  bool _isSameAttributeValues(
    Map<String, dynamic> variationAttributes,
    Map<String, dynamic> selected,
  ) {
    if (variationAttributes.length != selected.length) {
      return false;
    }

    return variationAttributes.entries.every((entry) {
      return selected[entry.key] == entry.value;
    });
  }

  /// Lấy các giá trị có thể chọn dựa trên những thuộc tính khác.
  Set<String> getAttributesAvailabilityInVariation(
    List<ProductVariationModel> variations,
    String attributeName,
  ) {
    final availableValues = <String>{};

    for (final variation in variations) {
      if (variation.stock <= 0) continue;

      final value = variation.attributeValues[attributeName];

      if (value != null && value.isNotEmpty) {
        availableValues.add(value);
      }
    }

    return availableValues;
  }

  num getVariationPrice() {
    final variation = selectedVariation.value;

    if (variation.id.isEmpty) return 0;

    if (variation.salePrice > 0 && variation.salePrice < variation.price) {
      return variation.salePrice;
    }

    return variation.price;
  }

  void getProductVariationStockStatus() {
    final variation = selectedVariation.value;

    if (variation.id.isEmpty) {
      variationStockStatus.value = '';
      return;
    }

    variationStockStatus.value = variation.stock > 0 ? 'Còn hàng' : 'Hết hàng';
  }

  bool isVariationSelected(ProductModel product) {
    final attributes = product.productAttributes ?? [];
    final variation = selectedVariation.value;

    if (attributes.isEmpty || variation.id.isEmpty) {
      return false;
    }

    if (selectedAttributes.length != attributes.length) {
      return false;
    }

    return _isSameAttributeValues(
      variation.attributeValues,
      Map<String, dynamic>.from(selectedAttributes),
    );
  }

  bool isSelectedVariationInStock() {
    final variation = selectedVariation.value;

    return variation.id.isNotEmpty && variation.stock > 0;
  }

  void resetSelectedAttributes({ProductModel? product}) {
    selectedAttributes.clear();
    variationStockStatus.value = '';
    selectedVariation.value = ProductVariationModel.empty();

    _currentProductId = product?.id;

    if (product != null) {
      _getImagesController(product.id)?.selectProductFallbackImage(product);
    }

    if (Get.isRegistered<CartController>()) {
      CartController.instance.productQuantityInCart.value = 0;
    }
  }
}
