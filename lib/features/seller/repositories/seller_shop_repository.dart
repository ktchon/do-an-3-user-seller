import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'package:shop_app/features/seller/models/seller_shop_model.dart';

enum SellerShopImageType { logo, cover }

class SellerShopRepository {
  SellerShopRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
    ImagePicker? imagePicker,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _storage = storage ?? FirebaseStorage.instance,
       _imagePicker = imagePicker ?? ImagePicker();

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;
  final ImagePicker _imagePicker;

  CollectionReference<Map<String, dynamic>> get _applications =>
      _db.collection('SellerApplications');

  CollectionReference<Map<String, dynamic>> get _shops => _db.collection('Shops');

  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Vui lòng đăng nhập để tiếp tục.');
    }

    return user.uid;
  }

  Future<SellerShopModel> getOrCreateMyShop() async {
    final uid = _currentUserId;

    final existingQuery = await _shops.where('ownerId', isEqualTo: uid).limit(1).get();

    if (existingQuery.docs.isNotEmpty) {
      final doc = existingQuery.docs.first;
      return SellerShopModel.fromSnapshot(doc);
    }

    final applicationQuery = await _applications
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'APPROVED')
        .limit(1)
        .get();

    if (applicationQuery.docs.isEmpty) {
      throw StateError('Hồ sơ bán hàng chưa được duyệt hoặc không tồn tại.');
    }

    final applicationDoc = applicationQuery.docs.first;
    final application = applicationDoc.data();

    final shopRef = _shops.doc();

    final now = FieldValue.serverTimestamp();

    final shopData = <String, dynamic>{
      'shopId': shopRef.id,
      'ownerId': uid,
      'applicationId': applicationDoc.id,

      'name': application['shopName'] ?? '',
      'description': application['description'] ?? '',

      'categoryIds': List<String>.from(application['categoryIds'] ?? const []),
      'categories': (application['categories'] as List<dynamic>? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(),

      'logo': '',
      'coverImage': '',
      'contactPhone': application['contactPhone'] ?? '',
      'contactEmail': application['contactEmail'] ?? '',
      'status': 'ACTIVE',
      'createdAt': now,
      'updatedAt': now,
    };

    await shopRef.set(shopData);

    final createdDoc = await shopRef.get();
    return SellerShopModel.fromSnapshot(createdDoc);
  }

  Future<SellerShopModel?> getMyShop() async {
    final uid = _currentUserId;

    final query = await _shops.where('ownerId', isEqualTo: uid).limit(1).get();

    if (query.docs.isEmpty) return null;

    return SellerShopModel.fromSnapshot(query.docs.first);
  }

  Future<String?> pickAndUploadImage({
    required SellerShopImageType type,
    int maxSizeInBytes = 5 * 1024 * 1024,
  }) async {
    final uid = _currentUserId;

    final pickedFile = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 90);

    if (pickedFile == null) return null;

    final extension = pickedFile.name.split('.').last.toLowerCase();

    const allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

    if (!allowedExtensions.contains(extension)) {
      throw ArgumentError('Định dạng ảnh không được hỗ trợ. Hãy chọn JPG, PNG hoặc WEBP.');
    }

    final Uint8List bytes = await pickedFile.readAsBytes();

    if (bytes.lengthInBytes > maxSizeInBytes) {
      throw ArgumentError('Dung lượng ảnh không được vượt quá 5 MB.');
    }

    final imageType = type == SellerShopImageType.logo ? 'logo' : 'cover';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'Shops/$uid/$imageType/$timestamp.$extension';

    final contentType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'application/octet-stream',
    };

    final ref = _storage.ref().child(path);

    final snapshot = await ref.putData(bytes, SettableMetadata(contentType: contentType));

    return snapshot.ref.getDownloadURL();
  }

  Future<void> updateMyShop({
    required String name,
    required String description,
    required String logo,
    required String coverImage,
    required String contactPhone,
    required String contactEmail,
  }) async {
    final uid = _currentUserId;

    final normalizedName = name.trim();
    final normalizedPhone = contactPhone.trim();
    final normalizedEmail = contactEmail.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Tên cửa hàng không được để trống.');
    }

    if (normalizedPhone.isEmpty) {
      throw ArgumentError('Vui lòng nhập số điện thoại liên hệ.');
    }

    if (normalizedEmail.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw ArgumentError('Email liên hệ không hợp lệ.');
    }

    final query = await _shops.where('ownerId', isEqualTo: uid).limit(1).get();

    if (query.docs.isEmpty) {
      throw StateError('Không tìm thấy hồ sơ cửa hàng.');
    }

    final shopDoc = query.docs.first;

    await shopDoc.reference.update({
      'name': normalizedName,
      'description': description.trim(),
      'logo': logo.trim(),
      'coverImage': coverImage.trim(),
      'contactPhone': normalizedPhone,
      'contactEmail': normalizedEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
