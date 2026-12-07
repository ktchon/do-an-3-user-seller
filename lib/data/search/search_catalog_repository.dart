import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/models/search/search_suggestion_model.dart';
import 'package:shop_app/utils/helpers/search_normalizer.dart';

class SearchCatalogResult {
  final List<ProductModel> products;
  final List<Map<String, dynamic>> shops;

  const SearchCatalogResult({required this.products, required this.shops});
}

class SearchCatalogRepository {
  SearchCatalogRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  List<ProductModel>? _cachedProducts;
  List<Map<String, dynamic>>? _cachedBrands;
  List<Map<String, dynamic>>? _cachedCategories;
  List<Map<String, dynamic>>? _cachedShops;

  String _normalize(String value) {
    return SearchNormalizer.normalize(value);
  }

  String _readText(dynamic value) {
    return (value ?? '').toString().trim();
  }

  bool _matches(String source, String keyword) {
    if (source.isEmpty || keyword.isEmpty) return false;

    return _normalize(source).contains(_normalize(keyword));
  }

  bool _isVisibleProduct(Map<String, dynamic> data) {
    final approvalStatus = _readText(data['approvalStatus']).toUpperCase();

    final legacyStatus = _readText(data['status']).toUpperCase();

    if (approvalStatus.isNotEmpty && approvalStatus != 'APPROVED') {
      return false;
    }

    if (data['isActive'] == false) return false;

    const hiddenStatuses = {'PENDING', 'REJECTED', 'INACTIVE', 'DISABLED', 'DRAFT'};

    if (approvalStatus.isEmpty && hiddenStatuses.contains(legacyStatus)) {
      return false;
    }

    return true;
  }

  Future<void> _loadCatalog() async {
    if (_cachedProducts != null &&
        _cachedBrands != null &&
        _cachedCategories != null &&
        _cachedShops != null) {
      return;
    }

    final results = await Future.wait([
      _firestore.collection('Products').get(),
      _firestore.collection('Brands').get(),
      _firestore.collection('Categories').get(),
      _firestore.collection('Shops').where('status', isEqualTo: 'ACTIVE').get(),
    ]);

    final productSnapshot = results[0] as QuerySnapshot<Map<String, dynamic>>;

    final brandSnapshot = results[1] as QuerySnapshot<Map<String, dynamic>>;

    final categorySnapshot = results[2] as QuerySnapshot<Map<String, dynamic>>;

    final shopSnapshot = results[3] as QuerySnapshot<Map<String, dynamic>>;

    _cachedProducts = productSnapshot.docs
        .where((doc) => _isVisibleProduct(doc.data()))
        .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
        .toList();

    _cachedBrands = brandSnapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();

    _cachedCategories = categorySnapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();

    _cachedShops = shopSnapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
  }

  String _brandName(ProductModel product) {
    final dynamic brand = product.brand;

    if (brand == null) return '';

    try {
      return _readText(brand.name);
    } catch (_) {
      return '';
    }
  }

  String _brandId(ProductModel product) {
    final dynamic brand = product.brand;

    if (brand == null) return '';

    try {
      return _readText(brand.id);
    } catch (_) {
      return '';
    }
  }

  String _categoryName(ProductModel product) {
    final categoryId = product.categoryId.trim();

    if (categoryId.isEmpty) return '';

    final matches = _cachedCategories!.where((item) => item['id'].toString() == categoryId);

    if (matches.isEmpty) return '';

    return _readText(matches.first['Name'] ?? matches.first['name']);
  }

  Future<List<ProductModel>> searchProductsByCategoryId(String categoryId) async {
    await _loadCatalog();

    if (categoryId.trim().isEmpty) return [];

    return _cachedProducts!
        .where((product) => product.categoryId.trim() == categoryId.trim())
        .toList();
  }

  Future<List<SearchSuggestionModel>> getSuggestions(String keyword) async {
    await _loadCatalog();

    final query = _normalize(keyword);

    if (query.isEmpty) return [];

    final suggestions = <SearchSuggestionModel>[];
    final seen = <String>{};

    void addSuggestion({
      required String id,
      required String title,
      required SearchSuggestionType type,
    }) {
      final normalizedTitle = _normalize(title);

      if (normalizedTitle.isEmpty || !normalizedTitle.contains(query)) {
        return;
      }

      final key = '${type.name}:$normalizedTitle';

      if (!seen.add(key)) return;

      suggestions.add(SearchSuggestionModel(id: id, title: title, type: type));
    }

    // 1. Gợi ý sản phẩm theo tên.
    for (final product in _cachedProducts!) {
      if (_matches(product.title, query) || _matches(product.searchName, query)) {
        addSuggestion(id: product.id, title: product.title, type: SearchSuggestionType.product);
      }
    }

    // 2. Gợi ý thương hiệu từ collection Brands.
    for (final brand in _cachedBrands!) {
      addSuggestion(
        id: _readText(brand['id']),
        title: _readText(brand['Name'] ?? brand['name']),
        type: SearchSuggestionType.brand,
      );
    }

    // 3. Gợi ý danh mục từ collection Categories.
    for (final category in _cachedCategories!) {
      addSuggestion(
        id: _readText(category['id']),
        title: _readText(category['Name'] ?? category['name']),
        type: SearchSuggestionType.category,
      );
    }

    // 4. Gợi ý cửa hàng từ collection Shops.
    for (final shop in _cachedShops!) {
      addSuggestion(
        id: _readText(shop['id']),
        title: _readText(shop['name']),
        type: SearchSuggestionType.shop,
      );
    }

    return suggestions.take(20).toList();
  }

  Future<SearchCatalogResult> search(
    String keyword, {
    SearchSuggestionType? type,
    String? selectedId,
  }) async {
    await _loadCatalog();

    final query = _normalize(keyword);

    if (query.isEmpty) {
      return const SearchCatalogResult(products: [], shops: []);
    }

    final id = (selectedId ?? '').trim();

    List<ProductModel> productResults = [];
    List<Map<String, dynamic>> shopResults = [];

    // Tìm kiếm theo loại gợi ý được chọn.
    if (type == SearchSuggestionType.product) {
      productResults = _cachedProducts!.where((product) {
        return _matches(product.title, keyword) || _matches(product.searchName, keyword);
      }).toList();
    } else if (type == SearchSuggestionType.brand) {
      productResults = _cachedProducts!.where((product) {
        final brandId = _brandId(product);
        final brandName = _brandName(product);

        return (id.isNotEmpty && brandId == id) || _matches(brandName, keyword);
      }).toList();
    } else if (type == SearchSuggestionType.category) {
      if (id.isNotEmpty) {
        productResults = await searchProductsByCategoryId(id);
      }
    } else if (type == SearchSuggestionType.shop) {
      shopResults = _cachedShops!.where((shop) {
        return (id.isNotEmpty && shop['id'].toString() == id);
      }).toList();

      productResults = _cachedProducts!.where((product) {
        return id.isNotEmpty && product.shopId == id;
      }).toList();
    } else {
      // Enter: tìm kiếm tổng hợp.
      productResults = _cachedProducts!.where((product) {
        return _matches(product.title, keyword) ||
            _matches(product.searchName, keyword) ||
            _matches(_brandName(product), keyword) ||
            _matches(_categoryName(product), keyword);
      }).toList();

      shopResults = _cachedShops!.where((shop) {
        return _matches(_readText(shop['name']), keyword);
      }).toList();
    }

    return SearchCatalogResult(products: productResults, shops: shopResults);
  }

  void clearCache() {
    _cachedProducts = null;
    _cachedBrands = null;
    _cachedCategories = null;
    _cachedShops = null;
  }
}
