import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shop_app/features/seller/models/seller_application_model.dart';

class SellerRepository {
  SellerRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _applications =>
      _db.collection('SellerApplications');

  CollectionReference<Map<String, dynamic>> get _categories => _db.collection('Categories');

  String get _currentUid {
    final uid = _auth.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw StateError('Vui lòng đăng nhập để đăng ký bán hàng.');
    }

    return uid;
  }

  /// Chỉ lấy danh mục cha: ParentId rỗng hoặc không tồn tại.
  Future<List<SellerCategoryOption>> fetchParentCategories() async {
    final snapshot = await _categories.get();

    final result = snapshot.docs
        .where((doc) {
          final parentId = (doc.data()['ParentId'] ?? '').toString().trim();
          return parentId.isEmpty;
        })
        .map(SellerCategoryOption.fromSnapshot)
        .where((category) {
          return category.name.trim().isNotEmpty;
        })
        .toList();

    result.sort((a, b) => a.name.compareTo(b.name));

    return result;
  }

  Future<SellerApplicationModel?> fetchMyApplication() async {
    final uid = _currentUid;
    final snapshot = await _applications.doc(uid).get();

    if (!snapshot.exists) return null;

    return SellerApplicationModel.fromSnapshot(snapshot);
  }

  /// Xác minh danh mục tồn tại và thực sự là danh mục cha.
  Future<List<Map<String, String>>> _validateCategories(List<String> categoryIds) async {
    final uniqueIds = categoryIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    if (uniqueIds.isEmpty) {
      throw ArgumentError('Vui lòng chọn ít nhất một danh mục cửa hàng.');
    }

    final result = <Map<String, String>>[];

    for (final id in uniqueIds) {
      final snapshot = await _categories.doc(id).get();

      if (!snapshot.exists) {
        throw ArgumentError('Danh mục "$id" không tồn tại.');
      }

      final data = snapshot.data()!;
      final parentId = (data['ParentId'] ?? '').toString().trim();

      if (parentId.isNotEmpty) {
        throw ArgumentError('Chỉ được đăng ký danh mục cha.');
      }

      final name = (data['Name'] ?? data['name'] ?? '').toString().trim();

      if (name.isEmpty) {
        throw ArgumentError('Danh mục "$id" chưa có tên hợp lệ.');
      }

      result.add({'categoryId': id, 'categoryName': name});
    }

    return result;
  }

  Future<void> submitApplication({
    required String shopName,
    required String description,
    required String contactPhone,
    required String contactEmail,
    required List<String> categoryIds,
  }) async {
    final uid = _currentUid;
    final ref = _applications.doc(uid);

    final categories = await _validateCategories(categoryIds);
    final normalizedCategoryIds = categories.map((category) => category['categoryId']!).toList();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final data = snapshot.data();

      if (snapshot.exists) {
        final status = data?['status'] as String? ?? '';

        if (status == SellerApplicationModel.approved) {
          throw StateError('Tài khoản đã được duyệt trở thành Seller.');
        }

        if (status == SellerApplicationModel.pending) {
          throw StateError('Hồ sơ đang chờ xét duyệt.');
        }

        if (status != SellerApplicationModel.rejected) {
          throw StateError('Trạng thái hồ sơ không hợp lệ.');
        }

        transaction.update(ref, {
          'userId': uid,
          'shopName': shopName.trim(),
          'description': description.trim(),
          'contactPhone': contactPhone.trim(),
          'contactEmail': contactEmail.trim(),
          'categoryIds': normalizedCategoryIds,
          'categories': categories,
          'status': SellerApplicationModel.pending,
          'rejectionReason': null,
          'reviewedBy': null,
          'reviewedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        transaction.set(ref, {
          'userId': uid,
          'shopName': shopName.trim(),
          'description': description.trim(),
          'contactPhone': contactPhone.trim(),
          'contactEmail': contactEmail.trim(),
          'categoryIds': normalizedCategoryIds,
          'categories': categories,
          'status': SellerApplicationModel.pending,
          'reviewedBy': null,
          'reviewedAt': null,
          'rejectionReason': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> markWelcomeAsSeen() async {
    final uid = _currentUid;
    final ref = _applications.doc(uid);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);

      if (!snapshot.exists) {
        throw StateError('Không tìm thấy hồ sơ Seller.');
      }

      final data = snapshot.data();

      if (data?['status'] != SellerApplicationModel.approved) {
        throw StateError('Hồ sơ chưa được duyệt.');
      }

      transaction.update(ref, {
        'sellerWelcomeSeen': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<SellerApplicationModel?> watchMyApplication() {
    final uid = _currentUid;

    return _applications.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return SellerApplicationModel.fromSnapshot(snapshot);
    });
  }
}
