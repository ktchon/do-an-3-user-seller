import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/data/shop_info/shop_repository.dart';
import 'package:shop_app/features/customer/models/shop_info/customer_shop_model.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/shop_information_card.dart';
import 'package:shop_app/features/customer/screens/shop_store_info/shop_store_screen.dart';

class ShopCategoryTab extends StatefulWidget {
  const ShopCategoryTab({super.key, required this.categoryId});

  final String categoryId;

  @override
  State<ShopCategoryTab> createState() => _ShopCategoryTabState();
}

class _ShopCategoryTabState extends State<ShopCategoryTab> {
  final ShopRepository _repository = ShopRepository();

  late Future<List<CustomerShopModel>> _shopsFuture;

  @override
  void initState() {
    super.initState();
    _loadShops();
  }

  @override
  void didUpdateWidget(covariant ShopCategoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.categoryId != widget.categoryId) {
      _loadShops();
    }
  }

  void _loadShops() {
    _shopsFuture = _repository.getActiveShopsByCategory(widget.categoryId);
  }

  Future<void> _refreshShops() async {
    setState(_loadShops);
    await _shopsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CustomerShopModel>>(
      future: _shopsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 40, color: Colors.redAccent),
                  const SizedBox(height: 12),
                  const Text('Không thể tải danh sách cửa hàng.', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  TextButton(onPressed: _refreshShops, child: const Text('Thử lại')),
                ],
              ),
            ),
          );
        }

        final shops = snapshot.data ?? [];

        if (shops.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refreshShops,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 100),
                Icon(Icons.storefront_outlined, size: 56, color: Colors.grey),
                SizedBox(height: 16),
                Center(
                  child: Text(
                    'Chưa có cửa hàng nào trong danh mục này.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _refreshShops,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(12),
            itemCount: shops.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final shop = shops[index];

              return ShopInformationCard(
                isStore: true,
                shopId: shop.id,
                onViewShop: () {
                  Get.to(() => ShopStoreScreen(shopId: shop.id));
                },
              );
            },
          ),
        );
      },
    );
  }
}
