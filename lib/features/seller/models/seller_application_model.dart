import 'package:cloud_firestore/cloud_firestore.dart';

class SellerApplicationModel {
  final String id;
  final String userId;
  final String shopName;
  final String description;
  final String contactPhone;
  final String contactEmail;
  final String status;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool welcomeSeen;

  const SellerApplicationModel({
    required this.id,
    required this.userId,
    required this.shopName,
    required this.description,
    required this.contactPhone,
    required this.contactEmail,
    required this.status,
    this.reviewedBy,
    this.reviewedAt,
    this.rejectionReason,
    this.createdAt,
    this.updatedAt,
    this.welcomeSeen = false,
  });

  static const String pending = 'PENDING';
  static const String approved = 'APPROVED';
  static const String rejected = 'REJECTED';

  bool get isPending => status == pending;
  bool get isApproved => status == approved;
  bool get isRejected => status == rejected;

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  factory SellerApplicationModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();

    if (data == null) {
      throw StateError('Hồ sơ đăng ký Seller không tồn tại.');
    }

    return SellerApplicationModel(
      id: snapshot.id,
      userId: data['userId'] as String? ?? '',
      shopName: data['shopName'] as String? ?? '',
      description: data['description'] as String? ?? '',
      contactPhone: data['contactPhone'] as String? ?? '',
      contactEmail: data['contactEmail'] as String? ?? '',
      status: data['status'] as String? ?? pending,
      reviewedBy: data['reviewedBy'] as String?,
      reviewedAt: _readDate(data['reviewedAt']),
      rejectionReason: data['rejectionReason'] as String?,
      createdAt: _readDate(data['createdAt']),
      updatedAt: _readDate(data['updatedAt']),
      welcomeSeen: data['sellerWelcomeSeen'] as bool? ?? false,
    );
  }
}
