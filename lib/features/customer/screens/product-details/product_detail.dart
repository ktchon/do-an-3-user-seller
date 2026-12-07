import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/src/extension_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_navigation/src/snackbar/snackbar.dart';
import 'package:get/get_state_manager/src/rx_flutter/rx_obx_widget.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:readmore/readmore.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/circular_container.dart';
import 'package:shop_app/common/widgets/icons/cart_counter_icon.dart';
import 'package:shop_app/common/widgets/products/favourite_icon/favourite_icon.dart';
import 'package:shop_app/common/widgets/text/section_heading.dart';
import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/chat/screens/chat_conversation_screen.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/shop_information_card.dart';
import 'package:shop_app/features/customer/controllers/products/cart_conntroller.dart';
import 'package:shop_app/features/customer/controllers/products/image_controller.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/controllers/products/recommendation_controller.dart';
import 'package:shop_app/features/customer/controllers/products/variation_controller.dart';
import 'package:shop_app/features/customer/controllers/reviews/review_controller.dart';
import 'package:shop_app/features/customer/models/cart_item_model.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/share_product_model.dart';
import 'package:shop_app/features/customer/screens/cart/cart.dart';
import 'package:shop_app/features/customer/screens/checkout/checkout.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/complementary_products_section.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/product_attributes.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/product_detail_image_slide.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/product_meta_data.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/rating_and_share.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/similar_products_section.dart';
import 'package:shop_app/features/customer/screens/product_reviews/product_reviews_rating.dart';
import 'package:shop_app/features/customer/screens/product_reviews/widgets/user_review_card.dart';
import 'package:shop_app/features/customer/screens/shop_store_info/shop_store_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class ProductDetail extends StatelessWidget {
  const ProductDetail({super.key, required this.product});
  final ProductModel product;
  @override
  Widget build(BuildContext context) {
    Get.put(ImagesController(), tag: product.id, permanent: false);

    final controller = CartController.instance;

    final variationController = Get.put(VariationController(), tag: product.id, permanent: false);

    variationController.initializeForProduct(product);
    final reviewController = ReviewController.instance;
    reviewController.fetchReviews(product.id);

    // Không cho thêm/mua sản phẩm phân loại khi chưa chọn đúng một biến thể
    // thuộc chính sản phẩm đang xem.
    bool validatePurchase() {
      if (!ProductController.instance.isVariableProduct(product)) {
        if (product.stock > 0) return true;
        Get.snackbar('Hết hàng', 'Sản phẩm hiện đã hết hàng.');
        return false;
      }

      final selected = variationController.selectedVariation.value;
      final matchedVariation = (product.productVariations ?? []).where(
        (variation) => variation.id.isNotEmpty && variation.id == selected.id,
      );

      if (selected.id.isEmpty || matchedVariation.isEmpty) {
        Get.snackbar('Chưa chọn phân loại', 'Vui lòng chọn đầy đủ phân loại sản phẩm.');
        return false;
      }

      if (selected.stock <= 0) {
        Get.snackbar('Hết hàng', 'Phân loại bạn chọn hiện đã hết hàng.');
        return false;
      }

      return true;
    }

    // Khởi tạo RecommendationController và load dữ liệu
    final recommendationController = Get.put(
      RecommendationController(),
      tag: product.id,
      permanent: false,
    );

    // Gọi load ngay khi build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      recommendationController.loadRecommendationsForProduct(product);
    });
    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Chi tiết sản phẩm',
          style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
        ),
        backgroundColor: TColors.primary,
        actions: [
          Padding(
            padding: EdgeInsets.only(top: 3),
            child: IconButton(
              tooltip: 'Nhắn tin với Shop',
              onPressed: _openShopChat,
              icon: const Icon(Iconsax.message_copy, color: Colors.white, size: 23),
            ),
          ),
          CartCounterIcon(colorCart: true, onPressed: () => Get.to(() => CartItemScreen())),
          Padding(
            padding: EdgeInsets.only(top: 3),
            child: CFavouriteIcon(productId: product.id),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.symmetric(horizontal: 20),
        height: 120,
        child: Obx(
          () => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: TColors.secondaryBackground,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    CircularContainer(
                      radius: 6,
                      width: 28,
                      height: 28,
                      onPressed: () => controller.productQuantityInCart.value < 1
                          ? null
                          : controller.productQuantityInCart.value -= 1,
                      backgroundColor: TColors.secondaryBackground,
                      padding: EdgeInsets.all(0),
                      child: Icon(Icons.remove),
                    ),
                    SizedBox(width: 10),
                    Text(
                      controller.productQuantityInCart.value.toString(),
                      style: TextStyle(fontSize: 16, color: Colors.black),
                    ),
                    SizedBox(width: 10),
                    CircularContainer(
                      radius: 6,
                      width: 28,
                      height: 28,
                      onPressed: () {
                        if (ProductController.instance.isVariableProduct(product)) {
                          final selected = variationController.selectedVariation.value;
                          final isProductVariation = (product.productVariations ?? []).any(
                            (variation) => variation.id.isNotEmpty && variation.id == selected.id,
                          );
                          if (!isProductVariation || selected.stock <= 0) return;
                          if (controller.productQuantityInCart.value >= selected.stock) {
                            Get.snackbar(
                              'Vượt quá tồn kho',
                              'Số lượng không thể vượt quá tồn kho của phân loại.',
                            );
                            return;
                          }
                        } else if (controller.productQuantityInCart.value >= product.stock) {
                          Get.snackbar(
                            'Vượt quá tồn kho',
                            'Số lượng không thể vượt quá tồn kho sản phẩm.',
                          );
                          return;
                        }
                        controller.productQuantityInCart.value += 1;
                      },
                      backgroundColor: TColors.secondaryBackground,
                      padding: EdgeInsets.all(0),
                      child: Icon(Icons.add),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color.fromARGB(255, 244, 252, 245),
                    ),
                    child: SizedBox(
                      width: 30,
                      child: IconButton(
                        onPressed: () {
                          if (validatePurchase()) {
                            controller.addToCart(
                              product,
                              selectedVariation:
                                  ProductController.instance.isVariableProduct(product)
                                  ? variationController.selectedVariation.value
                                  : null,
                            );
                          }
                        },
                        icon: Icon(Icons.add_shopping_cart, size: 30, color: TColors.buttonPrimary),
                      ),
                    ),
                  ),
                  SizedBox(width: 20),
                  SizedBox(
                    width: 160,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TColors.buttonPrimary,
                        side: const BorderSide(color: TColors.buttonPrimary, width: 0),
                      ),

                      onPressed: () {
                        final cartController = CartController.instance;

                        if (!validatePurchase()) return;

                        cartController.buyNow(
                          product,
                          selectedVariation: ProductController.instance.isVariableProduct(product)
                              ? variationController.selectedVariation.value
                              : null,
                        );

                        if (cartController.buyNowItems.isNotEmpty) {
                          Get.to(() => const CheckoutScreen());
                        }
                      },
                      child: Text('Mua ngay', style: TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Ảnh chính và ảnh phụ
            ProductImageSilder(product: product, controllerTag: product.id),
            Padding(
              padding: EdgeInsets.only(right: 16, left: 16, bottom: 20),
              child: Column(
                children: [
                  // Đánh giá, lượt bán và chia sẻ
                  RatingAndShare(
                    product: product,
                    shareProduct: ShareProductModel(
                      id: product.id,
                      title: product.title,
                      price: product.price,
                      salePrice: product.salePrice,
                      imageUrl: product.thumbnail,
                      productUrl: "https://shopapp.com/product/${product.id}",
                    ),
                  ),
                  // Giá, giảm giá, tên, trạng thái, thương hiệu
                  ProductMetaData(product: product),
                  // Các thuộc tính
                  if (ProductController.instance.isVariableProduct(product))
                    ProductAttributes(product: product),

                  if (ProductController.instance.isVariableProduct(product))
                    const SizedBox(height: 20),
                  // Bình luận, mô tả chi tiết.
                  SizedBox(height: 10),
                  SectionHeading(
                    textTitle: 'Mô tả sản phẩm',
                    showActionButton: false,
                    textColor: THelperFunctions.isDarkMode(context) ? Colors.white : Colors.black,
                  ),
                  SizedBox(height: 10),
                  // Mô tả chi tiết
                  ReadMoreText(
                    style: TextStyle(color: Colors.black),
                    trimCollapsedText: 'Đọc thêm',
                    trimExpandedText: 'Thu gọn',
                    trimLines: 2,
                    trimMode: TrimMode.Line,
                    moreStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    lessStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    product.description,
                  ),
                  // Bình luận
                  Divider(),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Obx(() {
                        final totalReview = reviewController.totalReviews;
                        return SectionHeading(
                          textTitle: 'Đánh giá ($totalReview)',
                          showActionButton: false,
                          textColor: THelperFunctions.isDarkMode(context)
                              ? Colors.white
                              : Colors.black,
                        );
                      }),

                      Row(
                        children: [
                          Text('Xem thêm'),
                          IconButton(
                            onPressed: () =>
                                Get.to(() => ProductReviewsRating(productId: product.id)),
                            icon: Icon(Iconsax.arrow_right_3_copy, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: 10),

                  FutureBuilder(
                    future: reviewController.fetchLatestReviews(product.id),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return CircularProgressIndicator();

                      final reviews = snapshot.data!;

                      if (reviews.isEmpty) {
                        return Text("Chưa có đánh giá");
                      }

                      return Column(
                        children: reviews.map((review) {
                          return UserReviewCard(review: review, item: CartItemModel.empty());
                        }).toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 30),

                  // Card thông tin của Shop
                  ShopInformationCard(
                    shopId: product.shopId,
                    onViewShop: () {
                      Get.to(() => ShopStoreScreen(shopId: product.shopId));
                    },
                  ),

                  const SizedBox(height: 30),

                  // ==================== GỢI Ý SẢN PHẨM ====================

                  // SẢN PHẨM TƯƠNG TỰ
                  SimilarProductsSection(
                    products: recommendationController.similarProducts,
                    controllerTag: product.id,
                  ),

                  const SizedBox(height: 24),

                  // SẢN PHẨM THƯỜNG MUA KÈM
                  ComplementaryProductsSection(
                    products: recommendationController.complementaryProducts,
                    controllerTag: product.id,
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openShopChat() async {
    try {
      final chatController = Get.isRegistered<ChatController>()
          ? Get.find<ChatController>()
          : Get.put(ChatController());

      final conversation = await chatController.openConversation(productId: product.id);

      if (conversation == null) {
        Get.snackbar(
          'Không thể mở tin nhắn',
          chatController.conversationError.value.isNotEmpty
              ? chatController.conversationError.value
              : 'Vui lòng thử lại sau.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      Get.to(() => ChatConversationScreen(conversationId: conversation.id, isSeller: false));
    } catch (error) {
      Get.snackbar('Lỗi', error.toString(), snackPosition: SnackPosition.BOTTOM);
    }
  }
}
