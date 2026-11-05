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

  String get _currentUid {
    final uid = _auth.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw StateError('Vui lòng đăng nhập để đăng ký bán hàng.');
    }

    return uid;
  }

  Future<SellerApplicationModel?> fetchMyApplication() async {
    final uid = _currentUid;
    final snapshot = await _applications.doc(uid).get();

    if (!snapshot.exists) return null;

    return SellerApplicationModel.fromSnapshot(snapshot);
  }

  Future<void> submitApplication({
    required String shopName,
    required String description,
    required String contactPhone,
    required String contactEmail,
  }) async {
    final uid = _currentUid;
    final ref = _applications.doc(uid);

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

        // Hồ sơ bị từ chối: cập nhật và gửi lại,
        // giữ nguyên createdAt và thông tin lịch sử xét duyệt.
        transaction.update(ref, {
          'userId': uid,
          'shopName': shopName.trim(),
          'description': description.trim(),
          'contactPhone': contactPhone.trim(),
          'contactEmail': contactEmail.trim(),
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
