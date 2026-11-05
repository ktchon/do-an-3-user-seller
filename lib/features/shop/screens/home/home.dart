import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_instance/get_instance.dart';
import 'package:get/get_navigation/src/extension_navigation.dart';
import 'package:get/get_state_manager/get_state_manager.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/primary_header_container.dart';
import 'package:shop_app/common/widgets/layouts/grid_layout.dart';
import 'package:shop_app/common/widgets/products/product_card_vartical.dart';
import 'package:shop_app/common/widgets/shimmer/vertical_product_shimmer.dart';
import 'package:shop_app/features/shop/controllers/products/product_controller.dart';
import 'package:shop_app/features/shop/screens/home/widgets/home_appbar.dart';
import 'package:shop_app/features/shop/screens/home/widgets/home_categories.dart';
import 'package:shop_app/features/shop/screens/home/widgets/promo_slider.dart';
import 'package:shop_app/utils/constants/colors.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ProductController());
    return Scaffold(
      backgroundColor: TColors.secondaryBackground,
      appBar: const HomeAppbar(),
      body: RefreshIndicator(
        onRefresh: () async {
          // Gọi hàm tải lại dữ liệu trong controller của bạn (ví dụ: fetchProducts hoặc loadProducts)
          await controller.fetchProducts();
        },
        child: SingleChildScrollView(
          physics:
              const AlwaysScrollableScrollPhysics(), // Quan trọng: Giúp kéo được ngay cả khi màn hình ngắn
          child: Column(
            children: [
              PrimaryHeaderContainer(
                child: Column(
                  children: [
                    SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [HomeCategories(), SizedBox(height: 30)],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(right: 12, left: 12, bottom: 12),
                child: Column(
                  children: [
                    PromoSlider(),
                    SizedBox(height: 20),
                    Obx(() {
                      if (controller.isLoading.value) return CVerticalProductShimmer();

                      if (controller.products.isEmpty) {
                        return Center(
                          child: Text(
                            'Không tìm thấy dữ liệu',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        );
                      }
                      return GridLayout(
                        itemCount: controller.products.length,
                        itemBuilder: (_, index) =>
                            ProductCardVartical(product: controller.products[index]),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
