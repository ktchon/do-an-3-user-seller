import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/images/banner_images.dart';
import 'package:shop_app/common/widgets/products/product_card_vartical.dart';
import 'package:shop_app/common/widgets/shimmer/vertical_product_shimmer.dart';
import 'package:shop_app/common/widgets/text/section_heading.dart';
import 'package:shop_app/features/customer/controllers/category_controller.dart';
import 'package:shop_app/features/customer/models/category_model.dart';
import 'package:shop_app/features/customer/screens/all_products/all_products.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/helpers/cloud_helper_functions.dart';

class SubCategoryScreen extends StatelessWidget {
  const SubCategoryScreen({super.key, required this.category});

  final CategoryModel category;

  @override
  Widget build(BuildContext context) {
    final controller = CategoryController.instance;

    return Scaffold(
      appBar: AppBar(
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          category.name,
          style: Theme.of(context).textTheme.headlineMedium!.apply(color: Colors.white),
        ),
        backgroundColor: TColors.primary,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner khuyến mãi
              const BannerImage(imageUrl: 'assets/banner/banner_3.png'),
              const SizedBox(height: 28),

              // Tiêu đề danh mục cha
              SectionHeading(
                showActionButton: true,
                textTitle: category.name,
                onPressed: () => Get.to(
                  () => AllProductsScreen(
                    title: category.name,
                    futureMethod: controller.getCategoryProducts(
                      categoryId: category.id,
                      limit: -1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Truy vấn trực tiếp sản phẩm theo category cha và hiển thị ProductCardVartical
              FutureBuilder(
                future: controller.getCategoryProducts(
                  categoryId: category.id,
                  limit: -1, // lấy tất cả sản phẩm thuộc danh mục cha
                ),
                builder: (context, snapshot) {
                  const loader = CVerticalProductShimmer();
                  final widget = CloudHelperFunctions.checkMultiRecordState(
                    snapshot: snapshot,
                    loader: loader,
                  );
                  if (widget != null) return widget;

                  final products = snapshot.data!;

                  return GridView.builder(
                    itemCount: products.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      mainAxisExtent: 300,
                    ),
                    itemBuilder: (_, index) {
                      return ProductCardVartical(product: products[index]);
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
