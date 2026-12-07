import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/utils/exceptions/firebase_exceptions.dart';
import 'package:shop_app/utils/exceptions/platform_exceptions.dart';

class ProductRepository extends GetxController {
  static ProductRepository get instance => Get.find<ProductRepository>();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _products => _db.collection('Products');

  // ============================================================
  // ERROR HANDLING
  // ============================================================

  Future<T> _handleErrors<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      throw CFirebaseException(e.code).message;
    } on PlatformException catch (e) {
      throw CPlatformException(e.code).message;
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // SELLER PRODUCT VISIBILITY
  // ============================================================

  /// Tương thích cả sản phẩm Seller mới và dữ liệu legacy từ đồ án trước.
  /// Nếu document có approvalStatus thì bắt buộc APPROVED + isActive=true.
  /// Nếu không có approvalStatus, áp dụng quy tắc legacy và loại trạng thái bị chặn.
  bool _isVisibleToCustomer(Map<String, dynamic> data) {
    final rawApproval = (data['approvalStatus'] ?? data['ApprovalStatus'] ?? '')
        .toString()
        .trim()
        .toUpperCase();
    if (rawApproval.isNotEmpty) {
      final active = data['isActive'] ?? data['IsActive'];
      return rawApproval == 'APPROVED' && active == true;
    }

    final rawStatus = (data['status'] ?? data['Status'] ?? '').toString().trim().toUpperCase();
    if (const {'PENDING', 'REJECTED', 'INACTIVE', 'DISABLED', 'DRAFT'}.contains(rawStatus)) {
      return false;
    }
    final active = data['isActive'] ?? data['IsActive'];
    return active != false && active != 0;
  }

  bool _matchesCategory(Map<String, dynamic> data, String? categoryId) {
    if (categoryId == null || categoryId.trim().isEmpty) return true;
    final value = (data['categoryId'] ?? data['CategoryId'] ?? '').toString();
    return value == categoryId;
  }

  bool _isFeatured(Map<String, dynamic> data) => (data['isFeatured'] ?? data['IsFeatured']) == true;

  /// Lấy dữ liệu trực tiếp rồi lọc tại client để không bỏ sót document legacy
  /// chỉ vì tên field khác chữ hoa/thường. Phù hợp quy mô hiện tại của đồ án.
  Future<List<ProductModel>> _getSellerProducts({
    String? categoryId,
    bool featuredOnly = false,
    int limit = -1,
  }) async {
    final snapshot = await _products.get();
    final products = snapshot.docs
        .where((doc) => _isVisibleToCustomer(doc.data()))
        .where((doc) => _matchesCategory(doc.data(), categoryId))
        .where((doc) => !featuredOnly || _isFeatured(doc.data()))
        .map(ProductModel.fromSnapshot)
        .toList();

    products.sort((a, b) {
      final ad = a.createdAt ?? a.date;
      final bd = b.createdAt ?? b.date;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });

    return limit >= 0 ? products.take(limit).toList() : products;
  }

  List<ProductModel> _mapVisibleDocuments(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs
        .where((doc) => _isVisibleToCustomer(doc.data()))
        .map(ProductModel.fromSnapshot)
        .toList();
  }

  // ============================================================
  // FEATURED PRODUCTS
  // ============================================================

  /// Lấy tối đa 12 sản phẩm nổi bật cho Home.
  Future<List<ProductModel>> getFeaturedProducts() async {
    return _handleErrors(() async {
      return _getSellerProducts(featuredOnly: true, limit: 12);
    });
  }

  /// Lấy tất cả sản phẩm Seller được đánh dấu nổi bật.
  Future<List<ProductModel>> getAllFeaturedProducts() async {
    return _handleErrors(() async {
      return _getSellerProducts(featuredOnly: true);
    });
  }

  // ============================================================
  // ALL PRODUCTS
  // ============================================================

  /// Lấy toàn bộ sản phẩm Seller đủ điều kiện hiển thị.
  Future<List<ProductModel>> getAllProducts({int limit = -1}) async {
    return _handleErrors(() async {
      return _getSellerProducts(limit: limit);
    });
  }

  // ============================================================
  // QUERY
  // ============================================================

  /// API tương thích với những màn hình đang truyền Query vào repository.
  ///
  /// Lưu ý: Query đầu vào phải nhắm tới collection Products.
  /// Kết quả vẫn được kiểm tra trạng thái Seller.
  Future<List<ProductModel>> fetchProductsByQuery(Query<Object?> query) async {
    return _handleErrors(() async {
      final snapshot = await query.get();

      return snapshot.docs
          .where((doc) {
            final data = doc.data();

            return data is Map<String, dynamic> && _isVisibleToCustomer(data);
          })
          .map((doc) {
            return ProductModel.fromMap(doc.id, Map<String, dynamic>.from(doc.data() as Map));
          })
          .toList();
    });
  }

  // ============================================================
  // FAVOURITES
  // ============================================================

  Future<List<ProductModel>> getFavouriteProducts(List<String> productIds) async {
    return _handleErrors(() async {
      if (productIds.isEmpty) {
        return <ProductModel>[];
      }

      final uniqueIds = productIds.toSet().toList();
      final result = <ProductModel>[];

      // Giới hạn mỗi truy vấn whereIn để tránh vượt giới hạn Firestore.
      for (var i = 0; i < uniqueIds.length; i += 30) {
        final end = (i + 30 < uniqueIds.length) ? i + 30 : uniqueIds.length;

        final batch = uniqueIds.sublist(i, end);

        final snapshot = await _products.where(FieldPath.documentId, whereIn: batch).get();

        result.addAll(_mapVisibleDocuments(snapshot.docs));
      }

      return result;
    });
  }

  // ============================================================
  // BRAND
  // ============================================================

  Future<List<ProductModel>> getProductsForBrand({required String brandId, int limit = -1}) async {
    return _handleErrors(() async {
      final products = await _getSellerProducts();

      final filtered = products.where((product) {
        return product.brand?.id.toString() == brandId;
      }).toList();

      if (limit >= 0) {
        return filtered.take(limit).toList();
      }

      return filtered;
    });
  }

  // ============================================================
  // CATEGORY
  // ============================================================

  /// Lấy sản phẩm Seller theo categoryId trực tiếp trong Products.
  ///
  /// Không truy vấn ProductCategory.
  Future<List<ProductModel>> getProductsForCategory({
    required String categoryId,
    int limit = 6,
  }) async {
    return _handleErrors(() async {
      if (categoryId.trim().isEmpty) {
        return <ProductModel>[];
      }

      return _getSellerProducts(categoryId: categoryId, limit: limit);
    });
  }

  // ============================================================
  // SIMILAR PRODUCTS
  // ============================================================

  Future<List<ProductModel>> getSimilarProducts({
    required String productId,
    required String categoryId,
    String brandId = '',
    int limit = 8,
  }) async {
    try {
      final products = await _getSellerProducts(categoryId: categoryId);

      final filtered = products.where((product) {
        if (product.id == productId) {
          return false;
        }

        if (brandId.isNotEmpty && product.brand?.id.toString() != brandId) {
          return false;
        }

        return true;
      }).toList();

      if (limit >= 0) {
        return filtered.take(limit).toList();
      }

      return filtered;
    } catch (_) {
      return [];
    }
  }

  // ============================================================
  // COMPLEMENTARY PRODUCTS
  // ============================================================

  Future<List<ProductModel>> getComplementaryProducts(List<String> ids) async {
    if (ids.isEmpty) {
      return [];
    }

    try {
      return await getFavouriteProducts(ids);
    } catch (_) {
      return [];
    }
  }

  // ============================================================
  // PURCHASE HISTORY RECOMMENDATIONS
  // ============================================================

  Future<List<ProductModel>> getRecommendationsFromPurchaseHistory(
    String userId, {
    int limit = 8,
  }) async {
    try {
      final orders = await _db.collection('Users').doc(userId).collection('Orders').get();

      final boughtProductIds = <String>{};

      for (final orderDoc in orders.docs) {
        final items = orderDoc.data()['items'];

        if (items is! Iterable) {
          continue;
        }

        for (final item in items) {
          if (item is! Map) {
            continue;
          }

          final productId = item['productId']?.toString() ?? '';

          if (productId.isNotEmpty) {
            boughtProductIds.add(productId);
          }
        }
      }

      if (boughtProductIds.isEmpty) {
        return [];
      }

      final products = await getFavouriteProducts(boughtProductIds.toList());

      if (limit >= 0) {
        return products.take(limit).toList();
      }

      return products;
    } catch (_) {
      return [];
    }
  }

  Future<ProductModel?> getProductById(String productId) async {
    return _handleErrors(() async {
      final id = productId.trim();

      if (id.isEmpty) {
        return null;
      }

      final snapshot = await _products.doc(id).get();

      if (!snapshot.exists) {
        return null;
      }

      final data = snapshot.data();

      if (data == null || !_isVisibleToCustomer(data)) {
        return null;
      }

      return ProductModel.fromSnapshot(snapshot);
    });
  }
}
