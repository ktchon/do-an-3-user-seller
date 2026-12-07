enum SearchSuggestionType { product, brand, category, shop }

class SearchSuggestionModel {
  final String id;
  final String title;
  final SearchSuggestionType type;

  const SearchSuggestionModel({required this.id, required this.title, required this.type});

  String get typeLabel {
    switch (type) {
      case SearchSuggestionType.product:
        return 'Sản phẩm';
      case SearchSuggestionType.brand:
        return 'Thương hiệu';
      case SearchSuggestionType.category:
        return 'Danh mục';
      case SearchSuggestionType.shop:
        return 'Cửa hàng';
    }
  }
}
