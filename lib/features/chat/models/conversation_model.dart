import 'package:cloud_firestore/cloud_firestore.dart';

class ConversationModel {
  final String id;
  final String customerId;
  final String shopId;
  final String sellerId;

  /// Sản phẩm đầu tiên dùng để tạo cuộc trò chuyện.
  /// Giá trị này được giữ nguyên trong suốt vòng đời Conversation.
  final String initialProductId;

  /// Sản phẩm Customer đang mở để trao đổi với Shop.
  /// Có thể thay đổi khi Customer mở sản phẩm khác của cùng Shop.
  final String activeProductId;

  final String lastMessage;
  final String lastMessageType;
  final String lastSenderType;
  final DateTime? lastMessageAt;

  final int customerUnreadCount;
  final int sellerUnreadCount;

  final String status;
  final String aiStatus;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ConversationModel({
    required this.id,
    required this.customerId,
    required this.shopId,
    required this.sellerId,
    required this.initialProductId,
    this.activeProductId = '',
    this.lastMessage = '',
    this.lastMessageType = 'TEXT',
    this.lastSenderType = '',
    this.lastMessageAt,
    this.customerUnreadCount = 0,
    this.sellerUnreadCount = 0,
    this.status = 'ACTIVE',
    this.aiStatus = 'AI_ACTIVE',
    this.createdAt,
    this.updatedAt,
  });

  static const String collectionName = 'Conversations';

  static const String statusActive = 'ACTIVE';
  static const String statusClosed = 'CLOSED';

  static const String aiActive = 'AI_ACTIVE';
  static const String sellerHandling = 'SELLER_HANDLING';
  static const String aiPaused = 'AI_PAUSED';

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  factory ConversationModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();

    if (data == null) {
      throw StateError('Conversation không tồn tại.');
    }

    return ConversationModel.fromMap(snapshot.id, data);
  }

  factory ConversationModel.fromMap(String id, Map<String, dynamic> data) {
    final initialProductId = (data['initialProductId'] ?? '').toString();

    // Tương thích dữ liệu Conversation cũ chưa có activeProductId.
    final storedActiveProductId = (data['activeProductId'] ?? '').toString().trim();

    return ConversationModel(
      id: id,
      customerId: data['customerId'] as String? ?? '',
      shopId: data['shopId'] as String? ?? '',
      sellerId: data['sellerId'] as String? ?? '',
      initialProductId: initialProductId,
      activeProductId: storedActiveProductId.isNotEmpty ? storedActiveProductId : initialProductId,
      lastMessage: data['lastMessage'] as String? ?? '',
      lastMessageType: data['lastMessageType'] as String? ?? 'TEXT',
      lastSenderType: data['lastSenderType'] as String? ?? '',
      lastMessageAt: _parseDate(data['lastMessageAt']),
      customerUnreadCount: (data['customerUnreadCount'] as num?)?.toInt() ?? 0,
      sellerUnreadCount: (data['sellerUnreadCount'] as num?)?.toInt() ?? 0,
      status: data['status'] as String? ?? statusActive,
      aiStatus: data['aiStatus'] as String? ?? aiActive,
      createdAt: _parseDate(data['createdAt']),
      updatedAt: _parseDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'shopId': shopId,
      'sellerId': sellerId,
      'initialProductId': initialProductId,
      'activeProductId': activeProductId,
      'lastMessage': lastMessage,
      'lastMessageType': lastMessageType,
      'lastSenderType': lastSenderType,
      'lastMessageAt': lastMessageAt == null ? null : Timestamp.fromDate(lastMessageAt!),
      'customerUnreadCount': customerUnreadCount,
      'sellerUnreadCount': sellerUnreadCount,
      'status': status,
      'aiStatus': aiStatus,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
    };
  }
}
