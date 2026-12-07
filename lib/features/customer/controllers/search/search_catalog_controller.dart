import 'dart:async';

import 'package:get/get.dart';
import 'package:shop_app/data/search/search_catalog_repository.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/search/search_suggestion_model.dart';

class SearchCatalogController extends GetxController {
  SearchCatalogController({SearchCatalogRepository? repository})
    : _repository = repository ?? SearchCatalogRepository();

  final SearchCatalogRepository _repository;

  final RxList<SearchSuggestionModel> suggestions = <SearchSuggestionModel>[].obs;

  final RxList<ProductModel> products = <ProductModel>[].obs;

  final RxList<Map<String, dynamic>> shops = <Map<String, dynamic>>[].obs;

  final RxBool isLoadingSuggestions = false.obs;
  final RxBool isLoadingResults = false.obs;

  final RxString errorMessage = ''.obs;

  Timer? _debounce;
  int _suggestionRequestId = 0;
  int _resultRequestId = 0;

  void onKeywordChanged(String keyword) {
    _debounce?.cancel();

    final value = keyword.trim();

    if (value.isEmpty) {
      suggestions.clear();
      isLoadingSuggestions.value = false;
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 300), () {
      loadSuggestions(value);
    });
  }

  Future<void> loadSuggestions(String keyword) async {
    final requestId = ++_suggestionRequestId;

    if (keyword.trim().isEmpty) {
      suggestions.clear();
      return;
    }

    isLoadingSuggestions.value = true;
    errorMessage.value = '';

    try {
      final result = await _repository.getSuggestions(keyword);

      if (requestId != _suggestionRequestId) return;

      suggestions.assignAll(result);
    } catch (e) {
      if (requestId != _suggestionRequestId) return;

      suggestions.clear();
      errorMessage.value = 'Không thể tải gợi ý tìm kiếm.';
    } finally {
      if (requestId == _suggestionRequestId) {
        isLoadingSuggestions.value = false;
      }
    }
  }

  Future<void> search(String keyword, {SearchSuggestionType? type, String? selectedId}) async {
    final requestId = ++_resultRequestId;
    final value = keyword.trim();

    if (value.isEmpty) {
      products.clear();
      shops.clear();
      return;
    }

    isLoadingResults.value = true;
    errorMessage.value = '';

    try {
      final result = await _repository.search(value, type: type, selectedId: selectedId);

      if (requestId != _resultRequestId) return;

      products.assignAll(result.products);
      shops.assignAll(result.shops);
    } catch (e) {
      if (requestId != _resultRequestId) return;

      products.clear();
      shops.clear();
      errorMessage.value = 'Đã xảy ra lỗi khi tìm kiếm.';
    } finally {
      if (requestId == _resultRequestId) {
        isLoadingResults.value = false;
      }
    }
  }

  void clearSuggestions() {
    _debounce?.cancel();
    _suggestionRequestId++;
    suggestions.clear();
    isLoadingSuggestions.value = false;
  }

  @override
  void onClose() {
    _debounce?.cancel();
    super.onClose();
  }
}
