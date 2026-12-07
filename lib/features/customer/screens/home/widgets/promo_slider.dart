import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/images/banner_images.dart';
import 'package:shop_app/common/widgets/custom_shapes/containers/circular_container.dart';
import 'package:shop_app/common/widgets/shimmer/shimmer.dart';
import 'package:shop_app/features/customer/controllers/banner_controller.dart';
import 'package:shop_app/utils/helpers/emulator_helper.dart';

class PromoSlider extends StatelessWidget {
  const PromoSlider({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(BannerController());
    return Obx(() {
      // 1. Cập nhật chiều cao của Shimmer khớp với 150pt
      if (controller.isLoading.value) {
        return const CShimmerEffect(width: double.infinity, height: 150);
      }

      if (controller.banners.isEmpty) {
        return const Center(child: Text('Không tìm thấy dữ liệu!'));
      } else {
        return Column(
          children: [
            CarouselSlider(
              options: CarouselOptions(
                height: 150,
                viewportFraction: 1.0,
                autoPlay: true,
                enlargeCenterPage: false,
                onPageChanged: (index, _) => controller.carousalCurrentIndex.value = index,
              ),
              items: controller.banners.map((banner) {
                final fixedImageUrl = fixEmulatorImageUrl(banner.imageUrl);
                return Builder(
                  builder: (BuildContext context) {
                    return SizedBox(
                      width: double.infinity, // Tràn full chiều ngang
                      height: 150,
                      child: BannerImage(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ), // Padding 2 bên lề màn hình
                        fit: BoxFit.cover, // Ảnh phủ đầy khung mà không bị méo hình
                        imageUrl: fixedImageUrl,
                        backgroundColor: Colors.white,
                        borderRadius: 16,
                        isNetworkImage: true,
                        onPressed: () => Get.toNamed(banner.targetScreen),
                      ),
                    );
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Center(
              child: Obx(
                () => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < controller.banners.length; i++)
                      CircularContainer(
                        height: 4,
                        width: 20,
                        margin: const EdgeInsets.only(right: 10),
                        backgroundColor: controller.carousalCurrentIndex.value == i
                            ? Colors.green
                            : Colors.grey,
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
    });
  }
}
