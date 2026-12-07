import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/common/widgets/products/product_card_compact.dart';
import 'package:shop_app/features/customer/controllers/shop_info/shop_information_controller.dart';
import 'package:shop_app/utils/constants/colors.dart';

class ShopInformationCard extends StatelessWidget {
  const ShopInformationCard({
    super.key,
    required this.shopId,
    this.onViewShop,
    this.isStore = false,
  });

  final String shopId;
  final VoidCallback? onViewShop;
  final bool isStore;

  @override
  Widget build(BuildContext context) {
    if (shopId.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final controller = Get.isRegistered<ShopInformationController>(tag: shopId)
        ? Get.find<ShopInformationController>(tag: shopId)
        : Get.put(ShopInformationController(shopId: shopId), tag: shopId);

    return Obx(() {
      if (controller.isLoading.value && controller.shop.value == null) {
        return const Padding(
          padding: EdgeInsets.all(30),
          child: Center(child: CircularProgressIndicator()),
        );
      }

      if (controller.errorMessage.value.isNotEmpty && controller.shop.value == null) {
        return _buildError(context, controller);
      }

      final shop = controller.shop.value;
      final statistics = controller.statistics.value;

      if (shop == null || statistics == null) {
        return const SizedBox.shrink();
      }

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: TColors.secondaryBackground,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ==========================================
            // 1. SHOP INFORMATION
            // ==========================================
            InkWell(
              onTap: onViewShop,
              borderRadius: BorderRadius.circular(10),
              child: Row(
                children: [
                  _buildShopLogo(shop.logo),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop.name.isEmpty ? 'Cửa hàng' : shop.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),

                        const SizedBox(height: 5),

                        Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 9,
                              color: shop.isOnline ? Colors.green : Colors.grey,
                            ),
                            const SizedBox(width: 5),

                            Expanded(
                              child: Text(
                                shop.activityLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.copyWith(color: Colors.grey),
                              ),
                            ),
                          ],
                        ),

                        if (shop.address.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  shop.address,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.copyWith(color: Colors.grey),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  OutlinedButton(
                    onPressed: onViewShop,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TColors.borderPrimary,
                      side: const BorderSide(color: TColors.borderPrimary),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Xem Shop', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ==========================================
            // 2. SHOP STATISTICS
            // ==========================================
            Row(
              children: [
                Expanded(
                  child: _buildStatistic(
                    context,
                    value: statistics.reviewCount == 0 ? '--' : statistics.formattedRating,
                    label: 'Đánh giá',
                    icon: Icons.star,
                    iconColor: Colors.amber,
                  ),
                ),

                _buildDivider(),

                Expanded(
                  child: _buildStatistic(
                    context,
                    value: statistics.productCount.toString(),
                    label: 'Sản phẩm',
                  ),
                ),

                _buildDivider(),

                Expanded(
                  child: _buildStatistic(
                    context,
                    value: statistics.formattedResponseRate,
                    label: 'Phản hồi Chat',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 14),

            // ==========================================
            // 3. BEST SELLING PRODUCTS
            // ==========================================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: isStore
                      ? Text(
                          'Các sản phẩm nổi bật',
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        )
                      : Text(
                          'Các sản phẩm khác của Shop',
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                ),
                IconButton(
                  onPressed: onViewShop,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_right, color: Colors.grey),
                ),
              ],
            ),

            const SizedBox(height: 6),

            if (controller.bestSellingProducts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text('Shop chưa có sản phẩm nào.', style: TextStyle(color: Colors.grey)),
                ),
              )
            else
              SizedBox(
                height: isStore ? 156 : 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: controller.bestSellingProducts.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final product = controller.bestSellingProducts[index];
                    return ProductCardCompact(
                      isStore: isStore,
                      product: product,
                      width: 128,
                      imageHeight: 96,
                    );
                  },
                ),
              ),

            if (controller.errorMessage.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Không thể cập nhật một số thông tin Shop.',
                  style: TextStyle(color: Colors.orange.shade800, fontSize: 12),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildShopLogo(String imageUrl) {
    return Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey.shade100,
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl.trim().isEmpty
          ? const Icon(Icons.storefront_outlined, size: 30, color: Colors.grey)
          : Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.storefront_outlined, color: Colors.grey),
            ),
    );
  }

  Widget _buildStatistic(
    BuildContext context, {
    required String value,
    required String label,
    IconData? icon,
    Color? iconColor,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 17, color: iconColor), const SizedBox(width: 3)],
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),

        const SizedBox(height: 5),

        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 38,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: Colors.grey.withValues(alpha: 0.25),
    );
  }

  Widget _buildError(BuildContext context, ShopInformationController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          const Icon(Icons.store_mall_directory_outlined, size: 35, color: Colors.grey),

          const SizedBox(height: 8),

          const Text('Không thể tải thông tin Shop.'),

          const SizedBox(height: 8),

          TextButton(onPressed: controller.refreshShopInformation, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}
