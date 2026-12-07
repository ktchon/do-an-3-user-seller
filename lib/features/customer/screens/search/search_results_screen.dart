import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/common/widgets/sortable/sortable_product.dart';
import 'package:shop_app/features/customer/controllers/search/search_catalog_controller.dart';
import 'package:shop_app/features/customer/models/search/search_suggestion_model.dart';
import 'package:shop_app/features/customer/screens/product-details/widgets/shop_information_card.dart';
import 'package:shop_app/features/customer/screens/shop_store_info/shop_store_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({
    super.key,
    required this.keyword,
    this.initialTab = 0,
    this.type,
    this.selectedId,
  });

  final String keyword;
  final int initialTab;
  final SearchSuggestionType? type;
  final String? selectedId;

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen>
    with SingleTickerProviderStateMixin {
  late final SearchCatalogController controller;
  late final TabController tabController;

  late final String controllerTag;

  @override
  void initState() {
    super.initState();

    controllerTag = 'search_results_${identityHashCode(this)}';

    controller = Get.put(SearchCatalogController(), tag: controllerTag);

    tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1).toInt(),
    );

    _loadResults();
  }

  Future<void> _loadResults() async {
    await controller.search(widget.keyword, type: widget.type, selectedId: widget.selectedId);
  }

  @override
  void dispose() {
    tabController.dispose();

    Get.delete<SearchCatalogController>(tag: controllerTag);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: TColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Kết quả: ${widget.keyword}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        bottom: TabBar(
          controller: tabController,
          labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
          unselectedLabelStyle: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          indicatorColor: Colors.black,
          tabs: const [
            Tab(text: 'Sản phẩm'),
            Tab(text: 'Cửa hàng'),
          ],
        ),
      ),
      body: Obx(() {
        if (controller.isLoadingResults.value) {
          return const Center(child: CircularProgressIndicator());
        }

        return TabBarView(
          controller: tabController,
          children: [_buildProductResults(), _buildShopResults()],
        );
      }),
    );
  }

  Widget _buildProductResults() {
    final products = controller.products.toList();

    if (products.isEmpty) {
      return const Center(child: Text('Không tìm thấy sản phẩm phù hợp.'));
    }

    // Dùng lại bộ lọc/sắp xếp hiện có trong AllProductsScreen.
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SortableProducts(products: products),
      ),
    );
  }

  Widget _buildShopResults() {
    final shops = controller.shops;

    if (shops.isEmpty) {
      return const Center(child: Text('Không tìm thấy cửa hàng phù hợp.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: shops.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final shop = shops[index];
        final shopId = (shop['id'] ?? '').toString();

        return ShopInformationCard(
          shopId: shopId,
          isStore: true,
          onViewShop: () {
            Get.to(() => ShopStoreScreen(shopId: shopId));
          },
        );
      },
    );
  }
}
