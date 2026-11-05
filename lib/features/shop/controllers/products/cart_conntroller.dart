import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_rx/src/rx_types/rx_types.dart';
import 'package:get/get_state_manager/src/simple/get_controllers.dart';
import 'package:shop_app/data/cart/cart_item_repository.dart';
import 'package:shop_app/features/shop/controllers/coupon/coupon_controller.dart';
import 'package:shop_app/features/shop/models/cart_item_model.dart';
import 'package:shop_app/features/shop/models/product_model.dart';
import 'package:shop_app/utils/constants/enums.dart';
import 'package:shop_app/utils/popups/loaders.dart';
import 'package:shop_app/utils/storage/storage_utility.dart';
import 'package:shop_app/features/shop/models/product_variation_model.dart';

class CartController extends GetxController {
  static CartController get instance => Get.find();
  final cartRepository = Get.put(CartRepository());
  // Các biến observable (reactive) để UI tự động cập nhật
  final RxInt noOfCartItems = 0.obs; // Tổng số sản phẩm trong giỏ (tổng quantity)
  final RxDouble totalCartPrice = 0.0.obs; // Tổng tiền giỏ hàng
  final RxInt productQuantityInCart =
      0.obs; // Số lượng tạm chọn cho sản phẩm hiện tại (trước khi add)
  final RxList<CartItemModel> cartItems = <CartItemModel>[].obs; // Danh sách các item trong giỏ
  final RxBool isBuyNow = false.obs;
  final RxList<CartItemModel> buyNowItems = <CartItemModel>[].obs;

  final couponController = CouponController.instance;
  List<CartItemModel> get currentItems => isBuyNow.value ? buyNowItems : selectedCartItems;
  CartController() {
    loadCartItems();
  }
  @override
  void onInit() {
    super.onInit();
    syncFromFirebase();
  }
  // ==================== SYNC FIREBASE ====================

  /// Đồng bộ giỏ hàng từ Firebase xuống local (merge)
  Future<void> syncFromFirebase() async {
    try {
      final cloudItems = await cartRepository.fetchAll();

      for (var cloudItem in cloudItems) {
        final index = cartItems.indexWhere(
          (local) =>
              local.productId == cloudItem.productId && local.variationId == cloudItem.variationId,
        );

        if (index >= 0) {
          // Đã có local → giữ quantity local (ưu tiên UI)
        } else {
          cartItems.add(cloudItem);
          selectedCartItemKeys.add(getCartItemKey(cloudItem));
        }
      }
      updateCart();
      saveCartItems();
    } catch (e) {
      CLoaders.errorSnackBar(title: 'Lỗi đồng bộ', message: e.toString());
    }
  }

  /// Đồng bộ toàn bộ giỏ hàng lên Firebase (dùng sau khi thay đổi lớn)
  Future<void> syncToFirebase() async {
    for (var item in cartItems) {
      await cartRepository.addOrUpdateItem(item);
    }
  }

  /// Thêm sản phẩm vào giỏ hàng
  /// Thêm sản phẩm vào giỏ hàng.
  /// Với sản phẩm variable, phải truyền đúng biến thể khách đã chọn.
  void addToCart(ProductModel product, {ProductVariationModel? selectedVariation}) {
    final quantity = productQuantityInCart.value;

    if (quantity < 1) {
      CLoaders.customToast(message: 'Vui lòng chọn số lượng');
      return;
    }

    final isVariable = _isVariableProduct(product);

    ProductVariationModel? variation;

    if (isVariable) {
      if (selectedVariation == null || selectedVariation.id.trim().isEmpty) {
        CLoaders.customToast(message: 'Vui lòng chọn đầy đủ phân loại sản phẩm.');
        return;
      }

      // Đối chiếu ID với danh sách biến thể thuộc chính sản phẩm này.
      // Không sử dụng trực tiếp một biến thể có thể còn sót từ sản phẩm khác.
      for (final item in product.productVariations ?? []) {
        if (item.id == selectedVariation.id) {
          variation = item;
          break;
        }
      }

      if (variation == null) {
        CLoaders.warningSnackBar(
          title: 'Biến thể không hợp lệ',
          message: 'Vui lòng chọn lại phân loại sản phẩm.',
        );
        return;
      }

      if (variation.stock <= 0) {
        CLoaders.warningSnackBar(title: 'Hết hàng', message: 'Biến thể bạn chọn đã hết hàng.');
        return;
      }

      if (quantity > variation.stock) {
        CLoaders.warningSnackBar(
          title: 'Vượt quá tồn kho',
          message: 'Số lượng vượt quá tồn kho của phân loại đã chọn.',
        );
        return;
      }
    } else {
      if (product.stock <= 0) {
        CLoaders.warningSnackBar(title: 'Hết hàng', message: 'Sản phẩm này đã hết hàng.');
        return;
      }

      if (quantity > product.stock) {
        CLoaders.warningSnackBar(
          title: 'Vượt quá tồn kho',
          message: 'Số lượng vượt quá tồn kho sản phẩm.',
        );
        return;
      }
    }

    final selectedCartItem = convertToCartItem(product, quantity, selectedVariation: variation);

    final index = cartItems.indexWhere(
      (item) =>
          item.productId == selectedCartItem.productId &&
          (item.variationId ?? '') == (selectedCartItem.variationId ?? ''),
    );

    if (index >= 0) {
      // Cập nhật số lượng theo giá trị đang hiển thị ở Product Detail.
      // Không cộng thêm lần nữa vì số lượng này có thể đã bao gồm
      // số lượng hiện có trong giỏ.
      cartItems[index] = selectedCartItem;
    } else {
      cartItems.add(selectedCartItem);
    }

    updateCart();

    selectedCartItemKeys.add(getCartItemKey(selectedCartItem));
    selectedCartItemKeys.refresh();

    CLoaders.customToast(message: 'Sản phẩm đã được thêm vào giỏ hàng.');
  }

  /// Tăng 1 sản phẩm vào giỏ (dùng cho nút +)
  void addOneToCart(CartItemModel item) {
    final index = cartItems.indexWhere(
      (cartItem) =>
          cartItem.productId == item.productId &&
          (cartItem.variationId ?? '') == (item.variationId ?? ''),
    );

    if (index < 0) return;

    final currentItem = cartItems[index];

    // stock = 0 có thể là dữ liệu giỏ hàng cũ chưa có snapshot.
    // Không áp dụng giới hạn từ snapshot cũ trong trường hợp này.
    if (currentItem.stock > 0 && currentItem.quantity >= currentItem.stock) {
      CLoaders.warningSnackBar(
        title: 'Vượt quá tồn kho',
        message: 'Số lượng đã đạt tồn kho hiện tại.',
      );
      return;
    }

    currentItem.quantity += 1;

    cartItems.refresh();
    updateCart();
  }

  /// Giảm 1 sản phẩm khỏi giỏ (dùng cho nút -)
  void removeOneFromCart(CartItemModel item) {
    int index = cartItems.indexWhere(
      (cartItem) =>
          cartItem.productId == item.productId && cartItem.variationId == item.variationId,
    );

    if (index >= 0) {
      if (cartItems[index].quantity > 1) {
        cartItems[index].quantity -= 1;
        cartItems.refresh();
        updateCart();
        cartRepository.addOrUpdateItem(cartItems[index]);
      } else {
        // Show dialog before completely removing
        cartItems[index].quantity == 1 ? removeFromCartDialog(index) : cartItems.removeAt(index);
      }
    }
  }

  /// Hiển thị dialog xác nhận xóa sản phẩm (khi số lượng còn 1)
  void removeFromCartDialog(int index) {
    Get.defaultDialog(
      backgroundColor: Colors.white,
      title: 'Xóa sản phẩm',
      middleText: 'Bạn có chắc chắn muốn xóa sản phẩm này khỏi giỏ hàng không?',

      // Custom nút Huỷ
      cancel: SizedBox(
        height: 40,
        width: 80,
        child: OutlinedButton(
          onPressed: () => Get.back(),
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Huỷ'),
        ),
      ),

      // Custom nút Xoá
      confirm: SizedBox(
        height: 40,
        width: 80,
        child: ElevatedButton(
          onPressed: () {
            final itemToRemove = cartItems[index];
            final itemKey = getCartItemKey(itemToRemove);

            // Xóa trạng thái chọn trước khi xóa sản phẩm.
            selectedCartItemKeys.remove(itemKey);

            // Xóa khỏi danh sách giỏ hàng.
            cartItems.removeAt(index);

            // Xóa trên Firebase.
            cartRepository.removeItem(itemToRemove);

            updateCart();

            CLoaders.customToast(message: 'Sản phẩm đã được xóa khỏi giỏ hàng.');

            Get.back();
          },
          style: ElevatedButton.styleFrom(
            side: BorderSide(color: Colors.red),
            backgroundColor: Colors.red,
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Xoá'),
        ),
      ),
    );
  }

  /// Chuyển đổi ProductModel thành CartItemModel.
  CartItemModel convertToCartItem(
    ProductModel product,
    int quantity, {
    ProductVariationModel? selectedVariation,
  }) {
    final isVariable = _isVariableProduct(product);

    final variation = isVariable ? selectedVariation : null;

    final originalPrice = variation?.price ?? product.price;
    final salePrice = variation?.salePrice ?? product.salePrice;

    // Chỉ áp dụng giá khuyến mãi nếu hợp lệ.
    final effectivePrice = salePrice > 0 && salePrice < originalPrice ? salePrice : originalPrice;

    final variationImage = variation?.image.trim() ?? '';

    final image = variationImage.isNotEmpty ? variationImage : product.thumbnail;

    return CartItemModel(
      productId: product.id,
      shopId: product.shopId,
      title: product.title,
      sku: variation?.sku.trim().isNotEmpty == true ? variation!.sku : product.sku,
      price: effectivePrice,
      quantity: quantity,
      stock: variation?.stock ?? product.stock,
      variationId: variation?.id ?? '',
      image: image,
      brandName: product.brand?.name ?? '',
      selectedVariation: variation == null
          ? null
          : Map<String, String>.from(variation.attributeValues),
    );
  }

  /// Cập nhật toàn bộ thông tin giỏ hàng (tổng tiền, số lượng, lưu local)
  void updateCart() {
    updateCartTotals();
    saveCartItems();
    cartItems.refresh();

    couponController.revalidateCoupon(currentTotalPrice);
    syncToFirebase();
  }

  /// Tính toán lại tổng tiền và tổng số lượng sản phẩm
  void updateCartTotals() {
    double calculatedTotalPrice = 0.0;
    int calculatedNoOfItems = 0;

    for (var item in cartItems) {
      calculatedTotalPrice += (item.price * item.quantity.toDouble());
      calculatedNoOfItems += item.quantity;
    }

    totalCartPrice.value = calculatedTotalPrice;
    noOfCartItems.value = calculatedNoOfItems;
  }

  /// Lưu danh sách giỏ hàng vào local storage (dạng JSON string list)
  void saveCartItems() {
    final cartItemStrings = cartItems.map((item) => item.toJson()).toList();
    CLocalStorage.instance().saveData('cartItems', cartItemStrings);
  }

  /// Tải giỏ hàng từ local storage khi khởi động app
  void loadCartItems() {
    final cartItemStrings = CLocalStorage.instance().readData<List<dynamic>>('cartItems');

    if (cartItemStrings != null) {
      cartItems.assignAll(
        cartItemStrings
            .map((item) => CartItemModel.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
      selectedCartItemKeys.assignAll(cartItems.map(getCartItemKey));
      updateCartTotals();
    }
  }

  /// Lấy tổng số lượng của một sản phẩm (tất cả biến thể) trong giỏ
  int getProductQuantityInCart(String productId) {
    return cartItems
        .where((item) => item.productId == productId)
        .fold(0, (previousValue, element) => previousValue + element.quantity);
  }

  /// Lấy số lượng của một biến thể cụ thể trong giỏ
  int getVariationQuantityInCart(String productId, String variationId) {
    final foundItem = cartItems.firstWhere(
      (item) => item.productId == productId && item.variationId == variationId,
      orElse: () => CartItemModel.empty(),
    );
    return foundItem.quantity;
  }

  void clearCart() {
    productQuantityInCart.value = 0;

    // Xóa cả danh sách sản phẩm và trạng thái checkbox.
    cartItems.clear();
    selectedCartItemKeys.clear();

    updateCart();

    cartRepository.clearAll();
  }

  /// Hoàn tất checkout và chỉ xóa những sản phẩm thực sự đã mua.
  ///
  /// - Checkout từ Cart: chỉ xóa các item đã chọn.
  /// - Buy Now: không tác động đến giỏ hàng thông thường.
  Future<void> completeCheckout(
    List<CartItemModel> purchasedItems, {
    required bool wasBuyNow,
  }) async {
    if (wasBuyNow) {
      buyNowItems.clear();
      isBuyNow.value = false;
      return;
    }

    if (purchasedItems.isEmpty) return;

    final purchasedKeys = purchasedItems.map(getCartItemKey).toSet();

    // Chỉ xóa các sản phẩm thuộc đơn hàng vừa tạo.
    final itemsToRemove = cartItems
        .where((item) => purchasedKeys.contains(getCartItemKey(item)))
        .toList();

    for (final item in itemsToRemove) {
      await cartRepository.removeItem(item);
    }

    cartItems.removeWhere((item) => purchasedKeys.contains(getCartItemKey(item)));

    selectedCartItemKeys.removeWhere(purchasedKeys.contains);

    // Cập nhật tổng tiền, lưu local và đồng bộ Firebase.
    updateCart();

    selectedCartItemKeys.refresh();
  }

  /// Cập nhật số lượng sản phẩm đã được thêm vào giỏ hàng.
  void updateAlreadyAddedProductCount(ProductModel product, {String? variationId}) {
    if (!_isVariableProduct(product)) {
      productQuantityInCart.value = getProductQuantityInCart(product.id);
      return;
    }

    if (variationId == null || variationId.isEmpty) {
      productQuantityInCart.value = 0;
      return;
    }

    productQuantityInCart.value = getVariationQuantityInCart(product.id, variationId);
  }

  void addOrderItemsToCart(List<CartItemModel> items) {
    for (var item in items) {
      int index = cartItems.indexWhere(
        (cartItem) =>
            cartItem.productId == item.productId && cartItem.variationId == item.variationId,
      );

      if (index >= 0) {
        /// Nếu đã có trong giỏ → cộng thêm số lượng
        cartItems[index].quantity += item.quantity;
      } else {
        /// Nếu chưa có → thêm mới
        cartItems.add(item);
        selectedCartItemKeys.add(getCartItemKey(item));
      }
    }

    updateCart();

    CLoaders.successSnackBar(
      title: "Thành công",
      message: "Sản phẩm đã được thêm lại vào giỏ hàng",
    );
  }

  void buyNow(ProductModel product, {ProductVariationModel? selectedVariation}) {
    final quantity = productQuantityInCart.value;

    if (quantity < 1) {
      CLoaders.customToast(message: 'Vui lòng chọn số lượng');
      return;
    }

    final isVariable = _isVariableProduct(product);

    ProductVariationModel? variation;

    if (isVariable) {
      if (selectedVariation == null || selectedVariation.id.isEmpty) {
        CLoaders.customToast(message: 'Vui lòng chọn biến thể');
        return;
      }

      for (final item in product.productVariations ?? []) {
        if (item.id == selectedVariation.id) {
          variation = item;
          break;
        }
      }

      if (variation == null || variation.stock <= 0) {
        CLoaders.warningSnackBar(title: 'Lỗi', message: 'Biến thể không hợp lệ hoặc đã hết hàng.');
        return;
      }

      if (quantity > variation.stock) {
        CLoaders.warningSnackBar(
          title: 'Vượt quá tồn kho',
          message: 'Số lượng vượt quá tồn kho của biến thể.',
        );
        return;
      }
    } else {
      if (product.stock <= 0 || quantity > product.stock) {
        CLoaders.warningSnackBar(
          title: 'Lỗi',
          message: 'Số lượng không hợp lệ hoặc vượt quá tồn kho.',
        );
        return;
      }
    }

    couponController.appliedCoupon.value = null;
    couponController.discount.value = 0;

    final item = convertToCartItem(product, quantity, selectedVariation: variation);

    isBuyNow.value = true;
    buyNowItems.assignAll([item]);

    couponController.revalidateCoupon(currentTotalPrice);
  }

  double get currentTotalPrice {
    double total = 0;
    for (var item in currentItems) {
      total += item.price * item.quantity;
    }
    return total;
  }

  bool _isVariableProduct(ProductModel product) {
    final type = product.productType.trim().toLowerCase().replaceFirst('producttype.', '');

    return type == 'variable';
  }

  /// Các cart item đang được chọn để thanh toán.
  /// Dùng productId + variationId để phân biệt từng biến thể.
  final RxSet<String> selectedCartItemKeys = <String>{}.obs;

  /// Tạo khóa duy nhất cho từng mặt hàng trong giỏ.
  String getCartItemKey(CartItemModel item) {
    final variationId = item.variationId?.trim() ?? '';

    return variationId.isEmpty ? item.productId : '${item.productId}_$variationId';
  }

  /// Danh sách mặt hàng được chọn để thanh toán.
  List<CartItemModel> get selectedCartItems {
    // Đọc .value để GetX ghi nhận dependency reactive.
    final selectedKeys = selectedCartItemKeys.value;

    return cartItems.where((item) => selectedKeys.contains(getCartItemKey(item))).toList();
  }

  /// Tổng tiền của các mặt hàng được chọn.
  double get selectedTotalPrice {
    return selectedCartItems.fold(0.0, (total, item) => total + item.price * item.quantity);
  }

  /// Tổng số lượng của các mặt hàng được chọn.
  int get selectedNoOfItems {
    return selectedCartItems.fold(0, (total, item) => total + item.quantity);
  }

  /// Kiểm tra tất cả mặt hàng đã được chọn chưa.
  bool get isAllCartItemsSelected {
    if (cartItems.isEmpty) return false;

    final selectedKeys = selectedCartItemKeys.value;

    return cartItems.every((item) => selectedKeys.contains(getCartItemKey(item)));
  }

  /// Kiểm tra có ít nhất một mặt hàng được chọn không.
  bool get hasSelectedCartItems => selectedCartItems.isNotEmpty;

  /// Chọn hoặc bỏ chọn một mặt hàng.
  void toggleCartItemSelection(CartItemModel item, bool selected) {
    final key = getCartItemKey(item);

    if (selected) {
      selectedCartItemKeys.add(key);
    } else {
      selectedCartItemKeys.remove(key);
    }
  }

  /// Chọn tất cả hoặc bỏ chọn tất cả.
  void toggleSelectAllCartItems(bool selected) {
    if (selected) {
      selectedCartItemKeys.assignAll(cartItems.map(getCartItemKey));
    } else {
      selectedCartItemKeys.clear();
    }
  }
}
