import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/data/search/search_repository.dart';
import 'package:shop_app/features/customer/controllers/search/search_controller.dart';
import 'package:shop_app/features/customer/controllers/search/search_catalog_controller.dart';
import 'package:shop_app/features/customer/models/search/search_suggestion_model.dart';
import 'package:shop_app/features/customer/screens/search/search_results_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';
import 'package:shop_app/utils/constants/sizes.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final CSearchController historyController;
  late final SearchCatalogController catalogController;
  late final SearchRepository searchRepository;

  late final TextEditingController textController;

  final RxString queryText = ''.obs;

  static const String _catalogTag = 'customer_search_page';

  @override
  void initState() {
    super.initState();

    historyController = Get.isRegistered<CSearchController>()
        ? Get.find<CSearchController>()
        : Get.put(CSearchController());

    searchRepository = Get.isRegistered<SearchRepository>()
        ? Get.find<SearchRepository>()
        : Get.put(SearchRepository());

    catalogController = Get.put(SearchCatalogController(), tag: _catalogTag);

    textController = TextEditingController();

    // fetchInitialData() trả về void nên không dùng await.
    historyController.fetchInitialData();
  }

  void _onTextChanged(String value) {
    queryText.value = value;
    catalogController.onKeywordChanged(value);
  }

  Future<void> _openSearchResults(
    String keyword, {
    SearchSuggestionType? type,
    String? selectedId,
  }) async {
    final value = keyword.trim();

    if (value.isEmpty) return;

    textController.text = value;

    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId != null) {
      await searchRepository.saveSearchHistory(userId, value);
      historyController.fetchInitialData();
    }

    final initialTab = type == SearchSuggestionType.shop ? 1 : 0;

    catalogController.clearSuggestions();

    Get.to(
      () => SearchResultsScreen(
        keyword: value,
        type: type,
        selectedId: selectedId,
        initialTab: initialTab,
      ),
    );
  }

  void _clearSearch() {
    textController.clear();
    queryText.value = '';
    catalogController.clearSuggestions();
  }

  @override
  void dispose() {
    textController.dispose();

    Get.delete<SearchCatalogController>(tag: _catalogTag);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = THelperFunctions.isDarkMode(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: TColors.primary,
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextFormField(
            controller: textController,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onTextChanged,
            onFieldSubmitted: (value) {
              _openSearchResults(value);
            },
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
              prefixIcon: const Icon(Iconsax.search_status_1_copy),
              prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              hintText: 'Tìm quần áo, điện thoại...',
              suffixIcon: IconButton(
                onPressed: _clearSearch,
                icon: const Icon(Icons.cancel_rounded),
              ),
              fillColor: dark ? TColors.grey : TColors.lightGrey,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),
      body: Obx(() {
        final query = queryText.value.trim();

        if (query.isNotEmpty) {
          if (catalogController.isLoadingSuggestions.value) {
            return const Center(child: CircularProgressIndicator());
          }

          return _buildSuggestionsList();
        }

        return _buildSearchHome();
      }),
    );
  }

  Widget _buildSearchHome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(TSizes.defaultSpace),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final recent = historyController.recentSearches;

            if (recent.isEmpty) {
              return const SizedBox.shrink();
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader('Tìm kiếm gần đây', onClear: historyController.clearRecent),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: recent.map((keyword) {
                    return ActionChip(
                      avatar: const Icon(Iconsax.clock, size: 15),
                      label: Text(keyword, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        _openSearchResults(keyword);
                      },
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: TSizes.spaceBtwSections),
              ],
            );
          }),

          _buildHeader('Xu hướng tìm kiếm', showClear: false),

          Obx(() {
            final trending = historyController.trendingSearches;

            if (trending.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Chưa có dữ liệu xu hướng tìm kiếm.',
                  style: TextStyle(color: Colors.grey),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: trending.length,
              itemBuilder: (_, index) {
                return ListTile(
                  leading: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: index < 3 ? Colors.red : Colors.grey,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  title: Text(trending[index]),
                  trailing: const Icon(Iconsax.trend_up, size: 18, color: Colors.grey),
                  dense: true,
                  onTap: () {
                    _openSearchResults(trending[index]);
                  },
                );
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeader(String title, {VoidCallback? onClear, bool showClear = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          if (showClear && onClear != null)
            TextButton(
              onPressed: onClear,
              child: const Text('Xóa', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsList() {
    return Obx(() {
      final suggestions = catalogController.suggestions;

      if (suggestions.isEmpty) {
        return const Center(
          child: Padding(
            padding: EdgeInsets.all(40),
            child: Text(
              'Không tìm thấy kết quả phù hợp',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ),
        );
      }

      return ListView.separated(
        itemCount: suggestions.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, index) {
          final suggestion = suggestions[index];

          return _buildSuggestionItem(suggestion);
        },
      );
    });
  }

  Widget _buildSuggestionItem(SearchSuggestionModel suggestion) {
    IconData icon;

    switch (suggestion.type) {
      case SearchSuggestionType.product:
        icon = Iconsax.box;
        break;
      case SearchSuggestionType.brand:
        icon = Iconsax.tag;
        break;
      case SearchSuggestionType.category:
        icon = Iconsax.category;
        break;
      case SearchSuggestionType.shop:
        icon = Iconsax.shop;
        break;
    }

    return ListTile(
      dense: true,
      leading: Icon(icon, size: 21, color: TColors.darkGrey),
      title: Text(suggestion.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        suggestion.typeLabel,
        style: const TextStyle(fontSize: 11, color: Colors.grey),
      ),
      onTap: () {
        _openSearchResults(suggestion.title, type: suggestion.type, selectedId: suggestion.id);
      },
    );
  }
}
