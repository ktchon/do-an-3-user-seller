import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:shop_app/features/seller/models/seller_reply_model.dart';

class ReviewModel {
  String id;
  String productId;
  String userId;
  String userName;
  String userAvatar;

  double rating;
  String comment;
  List<String> images;

  Map<String, String>? variation;

  int likes;
  DateTime createdAt;

  bool isAnonymous;
  bool isLiked;

  SellerReviewReply? sellerReply;

  ReviewModel({
    required this.id,
    required this.productId,
    required this.userId,
    required this.userName,
    required this.userAvatar,
    required this.rating,
    required this.comment,
    required this.images,
    this.variation,
    required this.likes,
    required this.createdAt,
    required this.isAnonymous,
    required this.isLiked,
    this.sellerReply,
  });

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'userId': userId,
    'userName': userName,
    'userAvatar': userAvatar,
    'rating': rating,
    'comment': comment,
    'images': images,
    'variation': variation,
    'likes': likes,
    'createdAt': createdAt,
    'isAnonymous': isAnonymous,
  };

  factory ReviewModel.fromSnapshot(doc) {
    final data = doc.data();

    final rawVariation = data['variation'];
    final rawSellerReply = data['sellerReply'];

    return ReviewModel(
      id: doc.id,
      productId: (data['productId'] ?? '').toString(),
      userId: (data['userId'] ?? '').toString(),
      userName: (data['userName'] ?? '').toString(),
      userAvatar: (data['userAvatar'] ?? '').toString(),
      rating: (data['rating'] as num?)?.toDouble() ?? 0,
      comment: (data['comment'] ?? '').toString(),
      images: List<String>.from(data['images'] ?? []),
      variation: rawVariation is Map ? Map<String, String>.from(rawVariation) : null,
      likes: (data['likes'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isAnonymous: data['isAnonymous'] ?? false,
      isLiked: data['isLiked'] ?? false,
      sellerReply: rawSellerReply is Map
          ? SellerReviewReply.fromMap(Map<String, dynamic>.from(rawSellerReply))
          : null,
    );
  }
}
