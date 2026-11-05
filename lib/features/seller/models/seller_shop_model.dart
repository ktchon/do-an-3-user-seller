import 'package:cloud_firestore/cloud_firestore.dart';

class SellerShopModel {
  final String id;
  final String ownerId;
  final String applicationId;
  final String name;
  final String description;
  final String logo;
  final String contactPhone;
  final String contactEmail;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String coverImage;

  const SellerShopModel({
    required this.id,
    required this.ownerId,
    required this.applicationId,
    required this.name,
    required this.description,
    required this.logo,
    required this.contactPhone,
    required this.contactEmail,
    required this.status,
    this.createdAt,
    this.updatedAt,
    this.coverImage = '',
  });

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  factory SellerShopModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();

    if (data == null) {
      throw StateError('Không tìm thấy hồ sơ cửa hàng.');
    }

    return SellerShopModel(
      id: snapshot.id,
      ownerId: data['ownerId'] as String? ?? '',
      applicationId: data['applicationId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      logo: data['logo'] as String? ?? '',
      contactPhone: data['contactPhone'] as String? ?? '',
      contactEmail: data['contactEmail'] as String? ?? '',
      status: data['status'] as String? ?? 'ACTIVE',
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
      coverImage: data['coverImage'] as String? ?? '',
    );
  }
}
