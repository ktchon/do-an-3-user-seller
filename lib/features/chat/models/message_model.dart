import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String clientMessageId;
  final String conversationId;

  final String senderId;
  final String senderType;
  final String messageType;

  final String content;
  final String? productId;
  final String? replyToMessageId;

  /// Danh sách ID sản phẩm AI/Seller đề xuất trong tin nhắn.
  final List<String> suggestedProductIds;

  /// Cho phép lưu dữ liệu card đã được chuẩn hóa nếu cần.
  final List<Map<String, dynamic>> productCards;

  final Map<String, dynamic>? aiMetadata;

  final String deliveryStatus;
  final DateTime? createdAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;

  final DateTime? deletedAt;
  final String? deletedBy;

  const MessageModel({
    required this.id,
    required this.clientMessageId,
    required this.conversationId,
    required this.senderId,
    required this.senderType,
    required this.messageType,
    required this.content,
    this.productId,
    this.replyToMessageId,
    this.suggestedProductIds = const [],
    this.productCards = const [],
    this.aiMetadata,
    this.deliveryStatus = statusSent,
    this.createdAt,
    this.deliveredAt,
    this.readAt,
    this.deletedAt,
    this.deletedBy,
  });

  // Sender types.
  static const String senderCustomer = 'CUSTOMER';
  static const String senderSeller = 'SELLER';
  static const String senderAI = 'AI';
  static const String senderSystem = 'SYSTEM';

  // Message types.
  static const String typeText = 'TEXT';
  static const String typeProduct = 'PRODUCT';
  static const String typeImage = 'IMAGE';
  static const String typeSystem = 'SYSTEM';

  // Delivery statuses.
  static const String statusSent = 'SENT';
  static const String statusDelivered = 'DELIVERED';
  static const String statusRead = 'READ';

  bool get isDeleted => deletedAt != null;

  bool get isRead => readAt != null || deliveryStatus == statusRead;

  bool get isDelivered =>
      deliveredAt != null || deliveryStatus == statusDelivered || deliveryStatus == statusRead;

  bool get hasProductSuggestions => suggestedProductIds.isNotEmpty || productCards.isNotEmpty;

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static List<String> _parseStringList(dynamic value) {
    if (value is! Iterable) return const [];

    return value
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
  }

  static List<Map<String, dynamic>> _parseProductCards(dynamic value) {
    if (value is! Iterable) return const [];

    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  factory MessageModel.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String conversationId,
  ) {
    final data = snapshot.data();

    if (data == null) {
      throw StateError('Message không tồn tại.');
    }

    return MessageModel.fromMap(snapshot.id, conversationId, data);
  }

  factory MessageModel.fromMap(String id, String conversationId, Map<String, dynamic> data) {
    final rawMetadata = data['aiMetadata'];
    final readAt = _parseDate(data['readAt']);
    final deliveredAt = _parseDate(data['deliveredAt']);

    // Tương thích các Message cũ chưa có deliveryStatus.
    final rawStatus = (data['deliveryStatus'] ?? '').toString().toUpperCase();

    final normalizedStatus = rawStatus.isNotEmpty
        ? rawStatus
        : readAt != null
        ? statusRead
        : deliveredAt != null
        ? statusDelivered
        : statusSent;

    return MessageModel(
      id: id,
      clientMessageId: data['clientMessageId']?.toString() ?? '',
      conversationId: conversationId,
      senderId: data['senderId']?.toString() ?? '',
      senderType: data['senderType']?.toString() ?? '',
      messageType: data['messageType']?.toString() ?? typeText,
      content: data['content']?.toString() ?? '',
      productId: data['productId']?.toString(),
      replyToMessageId: data['replyToMessageId']?.toString(),
      suggestedProductIds: _parseStringList(data['suggestedProductIds'] ?? data['productIds']),
      productCards: _parseProductCards(data['productCards']),
      aiMetadata: rawMetadata is Map ? Map<String, dynamic>.from(rawMetadata) : null,
      deliveryStatus: normalizedStatus,
      createdAt: _parseDate(data['createdAt']),
      deliveredAt: deliveredAt,
      readAt: readAt,
      deletedAt: _parseDate(data['deletedAt']),
      deletedBy: data['deletedBy']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientMessageId': clientMessageId,
      'senderId': senderId,
      'senderType': senderType,
      'messageType': messageType,
      'content': content,
      'productId': productId,
      'replyToMessageId': replyToMessageId,
      'suggestedProductIds': suggestedProductIds,
      'productCards': productCards,
      'aiMetadata': aiMetadata,
      'deliveryStatus': deliveryStatus,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'deliveredAt': deliveredAt == null ? null : Timestamp.fromDate(deliveredAt!),
      'readAt': readAt == null ? null : Timestamp.fromDate(readAt!),
      'deletedAt': deletedAt == null ? null : Timestamp.fromDate(deletedAt!),
      'deletedBy': deletedBy,
    };
  }
}
