import 'package:cloud_firestore/cloud_firestore.dart';

class SellerReviewReply {
  final String sellerId;
  final String shopId;
  final String sellerName;
  final String sellerAvatar;
  final String comment;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SellerReviewReply({
    required this.sellerId,
    required this.shopId,
    required this.sellerName,
    required this.sellerAvatar,
    required this.comment,
    this.createdAt,
    this.updatedAt,
  });

  factory SellerReviewReply.fromMap(Map<String, dynamic> data) {
    return SellerReviewReply(
      sellerId: (data['sellerId'] ?? '').toString(),
      shopId: (data['shopId'] ?? '').toString(),
      sellerName: (data['sellerName'] ?? '').toString(),
      sellerAvatar: (data['sellerAvatar'] ?? '').toString(),
      comment: (data['comment'] ?? '').toString(),
      createdAt: _parseDate(data['createdAt']),
      updatedAt: _parseDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
    'sellerId': sellerId,
    'shopId': shopId,
    'sellerName': sellerName,
    'sellerAvatar': sellerAvatar,
    'comment': comment,
    'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
    'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
  };

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
