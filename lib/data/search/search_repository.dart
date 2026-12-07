import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/utils/helpers/helper_functions.dart';
import '../../features/customer/models/product_model.dart';

class SearchRepository extends GetxController {
  static SearchRepository get instance => Get.find();
  final _db = FirebaseFirestore.instance;

  Future<List<ProductModel>> getAutocompleteSuggestions(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    final String searchKey = THelperFunctions.removeDiacritics(cleanQuery.toLowerCase());

    print('🔍 Query key: "$searchKey"');

    try {
      final snapshot = await _db
          .collection('Products')
          .orderBy('SearchName')
          .where('SearchName', isGreaterThanOrEqualTo: searchKey)
          .where('SearchName', isLessThanOrEqualTo: '$searchKey\uf8ff')
          .limit(10)
          .get();

      final results = snapshot.docs.map((doc) => ProductModel.fromSnapshot(doc)).toList();

      print('✅ Found ${results.length} results for "$searchKey"');

      return results;
    } catch (e) {
      print('❌ Firestore error: $e');
      return [];
    }
  }

  // 2. Lưu lịch sử tìm kiếm vào Firebase của User
  Future<void> saveSearchHistory(String userId, String keyword) async {
    try {
      final historyRef = _db.collection('Users').doc(userId).collection('SearchHistory');

      // Kiểm tra nếu từ khóa đã tồn tại thì cập nhật timestamp, chưa thì thêm mới
      final existing = await historyRef.where('keyword', isEqualTo: keyword).get();

      if (existing.docs.isNotEmpty) {
        await existing.docs.first.reference.update({'timestamp': FieldValue.serverTimestamp()});
      } else {
        await historyRef.add({'keyword': keyword, 'timestamp': FieldValue.serverTimestamp()});
      }
    } catch (e) {
      print("Không thể lưu lịch sử: $e");
    }
  }

  // 3. Lấy lịch sử tìm kiếm gần đây
  Future<List<String>> getRecentSearches(String userId) async {
    final snapshot = await _db
        .collection('Users')
        .doc(userId)
        .collection('SearchHistory')
        .orderBy('timestamp', descending: true)
        .limit(10)
        .get();
    return snapshot.docs.map((doc) => doc['keyword'] as String).toList();
  }

  // 4. Lấy Trending (Dựa trên sản phẩm bán chạy nhất - field 'Sold' trong data của bạn)
  Future<List<String>> getTrendingSearches() async {
    try {
      // Đọc lịch sử tìm kiếm từ tất cả Users/{userId}/SearchHistory.
      final snapshot = await _db.collectionGroup('SearchHistory').get();

      final Map<String, int> keywordCounts = {};
      final Map<String, String> displayKeywords = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final keyword = (data['keyword'] ?? '').toString().trim();

        if (keyword.isEmpty) continue;

        final normalized = THelperFunctions.removeDiacritics(keyword.toLowerCase()).trim();

        if (normalized.isEmpty) continue;

        keywordCounts[normalized] = (keywordCounts[normalized] ?? 0) + 1;

        // Giữ cách viết của lần xuất hiện đầu tiên.
        displayKeywords.putIfAbsent(normalized, () => keyword);
      }

      final sortedKeywords = keywordCounts.keys.toList()
        ..sort((a, b) {
          final countCompare = keywordCounts[b]!.compareTo(keywordCounts[a]!);

          if (countCompare != 0) return countCompare;

          return a.compareTo(b);
        });

      return sortedKeywords.take(6).map((key) => displayKeywords[key]!).toList();
    } catch (e) {
      debugPrint('Không thể tải xu hướng tìm kiếm: $e');
      return [];
    }
  }
}
