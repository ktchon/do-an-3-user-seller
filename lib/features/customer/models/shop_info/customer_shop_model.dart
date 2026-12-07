import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerShopModel {
  final String id;
  final String ownerId;
  final String name;
  final String description;
  final String logo;
  final String coverImage;
  final String address;
  final String status;
  final DateTime? lastActiveAt;

  const CustomerShopModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.description,
    required this.logo,
    required this.coverImage,
    required this.address,
    required this.status,
    this.lastActiveAt,
  });

  factory CustomerShopModel.fromMap(
    String id,
    Map<String, dynamic> data, {
    DateTime? lastActiveAt,
  }) {
    return CustomerShopModel(
      id: id,
      ownerId: (data['ownerId'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      logo: (data['logo'] ?? '').toString(),
      coverImage: (data['coverImage'] ?? '').toString(),
      address: _parseAddress(data['address']),
      status: (data['status'] ?? '').toString(),
      lastActiveAt: lastActiveAt,
    );
  }

  static String _parseAddress(dynamic value) {
    if (value == null) return '';

    if (value is String) return value.trim();

    if (value is Map) {
      final parts = [
        value['Street'] ?? value['street'],
        value['State'] ?? value['state'],
        value['City'] ?? value['city'],
        value['Country'] ?? value['country'],
      ];

      return parts
          .where((item) => item != null && item.toString().trim().isNotEmpty)
          .map((item) => item.toString().trim())
          .toSet()
          .join(', ');
    }

    return '';
  }

  bool get isOnline {
    if (lastActiveAt == null) return false;

    final difference = DateTime.now().difference(lastActiveAt!);

    return difference.isNegative || difference.inMinutes <= 5;
  }

  String get activityLabel {
    if (lastActiveAt == null) return 'Chưa cập nhật trạng thái';

    final difference = DateTime.now().difference(lastActiveAt!);

    if (difference.isNegative || difference.inMinutes <= 5) {
      return 'Đang hoạt động';
    }

    if (difference.inHours < 1) {
      return 'Hoạt động ${difference.inMinutes} phút trước';
    }

    if (difference.inHours < 24) {
      return 'Hoạt động ${difference.inHours} giờ trước';
    }

    if (difference.inHours < 48) {
      return 'Hoạt động hôm qua';
    }

    return 'Hoạt động ${difference.inDays} ngày trước';
  }

  static DateTime? parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
