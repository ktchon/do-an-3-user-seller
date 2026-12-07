import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

import '../../controllers/seller_products_controller.dart';
import '../../models/seller_product_model.dart';
import 'widgets/seller_product_card.dart';

class SellerProductsScreen extends StatefulWidget {
  const SellerProductsScreen({
    super.key,
    required this.shopId,
    required this.onAddProduct,
    required this.onOpenProduct,
  });

  final String shopId;
  final VoidCallback onAddProduct;
  final ValueChanged<SellerProductModel> onOpenProduct;

  @override
  State<SellerProductsScreen> createState() => _SellerProductsScreenState();
}

class _SellerProductsScreenState extends State<SellerProductsScreen> {
  late final String _controllerTag;
  late final SellerProductsController controller;

  @override
  void initState() {
    super.initState();

    _controllerTag = 'seller_products_${widget.shopId}';

    controller = Get.put(SellerProductsController(shopId: widget.shopId), tag: _controllerTag);
  }

  @override
  void dispose() {
    if (Get.isRegistered<SellerProductsController>(tag: _controllerTag)) {
      Get.delete<SellerProductsController>(tag: _controllerTag);
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SellerScaffold(
      title: 'Quản lý sản phẩm',
      appBarBackgroundColor: TColors.primarySeller,
      appBarForegroundColor: Colors.white,
      body: Column(
        children: [
          _buildSummary(),
          _buildSearch(),
          _buildFilter(),
          Expanded(child: _buildProductList()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: TColors.primaryBackgroundSeller,
        onPressed: widget.onAddProduct,
        icon: const Icon(Icons.add),
        label: const Text('Thêm sản phẩm'),
      ),
    );
  }

  Widget _buildSummary() {
    return Obx(() {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(
          children: [
            Expanded(
              child: _SummaryItem(
                label: 'Tổng sản phẩm',
                value: controller.totalProducts,
                color: Colors.blue,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Chờ duyệt',
                value: controller.pendingCount,
                color: Colors.orange,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Đã duyệt',
                value: controller.approvedCount,
                color: Colors.green,
              ),
            ),
            Expanded(
              child: _SummaryItem(
                label: 'Từ chối',
                value: controller.rejectedCount,
                color: Colors.red,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        onChanged: controller.setSearchQuery,
        decoration: InputDecoration(
          hintText: 'Tìm theo tên hoặc SKU...',
          prefixIcon: const Icon(Icons.search),
          filled: true,
          fillColor: TColors.primaryBackgroundSeller,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).dividerColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Theme.of(context).dividerColor),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildFilter() {
    return Obx(() {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            _filterChip('Tất cả', SellerProductFilter.all),
            _filterChip('Chờ duyệt', SellerProductFilter.pending),
            _filterChip('Đã duyệt', SellerProductFilter.approved),
            _filterChip('Bị từ chối', SellerProductFilter.rejected),
            _filterChip('Đang bán', SellerProductFilter.active),
            _filterChip('Ngừng bán', SellerProductFilter.inactive),
          ],
        ),
      );
    });
  }

  Widget _filterChip(String label, SellerProductFilter filter) {
    final selected = controller.selectedFilter.value == filter;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        backgroundColor: TColors.primaryBackgroundSeller,

        label: Text(label),
        selected: selected,
        labelStyle: TextStyle(
          color: selected ? Colors.white : Colors.black87,
          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
        ),
        onSelected: (_) => controller.setFilter(filter),
      ),
    );
  }

  Widget _buildProductList() {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.hasError.value) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48, color: Colors.grey),
                const SizedBox(height: 12),
                Text(controller.errorMessage.value, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: controller.loadProducts,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        );
      }

      final items = controller.filteredProducts;

      if (items.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.inventory_2_outlined, size: 56, color: Colors.grey),
                const SizedBox(height: 12),
                Text(
                  controller.products.isEmpty
                      ? 'Cửa hàng chưa có sản phẩm.'
                      : 'Không tìm thấy sản phẩm phù hợp.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final product = items[index];

          return SellerProductCard(
            key: ValueKey(product.id),
            product: product,
            onTap: () => widget.onOpenProduct(product),
            onToggleActive: (isActive) {
              controller.setProductActive(product, isActive: isActive);
            },
          );
        },
      );
    });
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
