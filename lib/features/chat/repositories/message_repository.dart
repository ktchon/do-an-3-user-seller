import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:shop_app/features/chat/models/message_model.dart';

class MessagePage {
  final List<MessageModel> messages;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;

  const MessagePage({required this.messages, required this.lastDocument, required this.hasMore});
}

class MessageRepository {
  MessageRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const int defaultPageSize = 30;
  static const int maxMessageLength = 4000;
  static const int maxBatchSize = 400;

  CollectionReference<Map<String, dynamic>> _messages(String conversationId) {
    return _firestore.collection('Conversations').doc(conversationId).collection('Messages');
  }

  DocumentReference<Map<String, dynamic>> _conversation(String conversationId) {
    return _firestore.collection('Conversations').doc(conversationId);
  }

  String _resolveCurrentUserType(Map<String, dynamic> conversationData, String uid) {
    final customerId = (conversationData['customerId'] ?? '').toString();

    final sellerId = (conversationData['sellerId'] ?? '').toString();

    if (uid == customerId) {
      return MessageModel.senderCustomer;
    }

    if (uid == sellerId) {
      return MessageModel.senderSeller;
    }

    throw StateError('Bạn không có quyền thao tác trong cuộc trò chuyện này.');
  }

  List<String> _incomingSenderTypes(String currentUserType) {
    if (currentUserType == MessageModel.senderCustomer) {
      return [MessageModel.senderSeller, MessageModel.senderAI];
    }

    if (currentUserType == MessageModel.senderSeller) {
      return [MessageModel.senderCustomer, MessageModel.senderAI];
    }

    throw StateError('Loại tài khoản không hợp lệ.');
  }

  // ============================================================
  // REALTIME MESSAGES
  // ============================================================

  Stream<List<MessageModel>> watchMessages(String conversationId, {int limit = defaultPageSize}) {
    return _messages(conversationId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => MessageModel.fromSnapshot(doc, conversationId)).toList(),
        );
  }

  // ============================================================
  // PAGINATION
  // ============================================================

  Future<MessagePage> fetchMessages(
    String conversationId, {
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = defaultPageSize,
  }) async {
    if (conversationId.trim().isEmpty) {
      throw ArgumentError('conversationId không được để trống.');
    }

    Query<Map<String, dynamic>> query = _messages(
      conversationId,
    ).orderBy('createdAt', descending: true).limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final snapshot = await query.get();

    final messages = snapshot.docs
        .map((doc) => MessageModel.fromSnapshot(doc, conversationId))
        .toList();

    return MessagePage(
      messages: messages,
      lastDocument: snapshot.docs.isEmpty ? null : snapshot.docs.last,
      hasMore: snapshot.docs.length == limit,
    );
  }

  // ============================================================
  // SEND TEXT MESSAGE
  // ============================================================

  Future<MessageModel> sendTextMessage({
    required String conversationId,
    required String content,
    String? productId,
    String? replyToMessageId,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập để gửi tin nhắn.');
    }

    final normalizedContent = content.trim();

    if (normalizedContent.isEmpty) {
      throw ArgumentError('Nội dung tin nhắn không được để trống.');
    }

    if (normalizedContent.length > maxMessageLength) {
      throw ArgumentError('Tin nhắn không được vượt quá $maxMessageLength ký tự.');
    }

    final normalizedConversationId = conversationId.trim();

    if (normalizedConversationId.isEmpty) {
      throw ArgumentError('conversationId không được để trống.');
    }

    final normalizedProductId = productId?.trim();

    final conversationRef = _conversation(normalizedConversationId);

    final messageRef = _messages(normalizedConversationId).doc();

    final now = DateTime.now();

    late String senderType;

    await _firestore.runTransaction((transaction) async {
      final conversationSnapshot = await transaction.get(conversationRef);

      if (!conversationSnapshot.exists) {
        throw StateError('Cuộc trò chuyện không tồn tại.');
      }

      final conversationData = conversationSnapshot.data();

      if (conversationData == null) {
        throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
      }

      final status = (conversationData['status'] ?? '').toString().trim().toUpperCase();

      if (status != 'ACTIVE') {
        throw StateError('Cuộc trò chuyện đã đóng.');
      }

      senderType = _resolveCurrentUserType(conversationData, user.uid);

      // Kiểm tra sản phẩm đính kèm thuộc đúng Shop.
      if (normalizedProductId != null && normalizedProductId.isNotEmpty) {
        final productRef = _firestore.collection('Products').doc(normalizedProductId);

        final productSnapshot = await transaction.get(productRef);

        if (!productSnapshot.exists) {
          throw StateError('Sản phẩm đính kèm không tồn tại.');
        }

        final productData = productSnapshot.data();

        if (productData == null || productData['shopId'] != conversationData['shopId']) {
          throw StateError('Sản phẩm không thuộc cửa hàng trong cuộc trò chuyện.');
        }
      }

      transaction.set(messageRef, {
        'clientMessageId': messageRef.id,
        'senderId': user.uid,
        'senderType': senderType,
        'messageType': MessageModel.typeText,
        'content': normalizedContent,
        'productId': normalizedProductId?.isEmpty == true ? null : normalizedProductId,
        'replyToMessageId': replyToMessageId,
        'suggestedProductIds': <String>[],
        'productCards': <Map<String, dynamic>>[],
        'aiMetadata': null,
        'deliveryStatus': MessageModel.statusSent,
        'createdAt': FieldValue.serverTimestamp(),
        'deliveredAt': null,
        'readAt': null,
        'deletedAt': null,
        'deletedBy': null,
      });
    });

    return MessageModel(
      id: messageRef.id,
      clientMessageId: messageRef.id,
      conversationId: normalizedConversationId,
      senderId: user.uid,
      senderType: senderType,
      messageType: MessageModel.typeText,
      content: normalizedContent,
      productId: normalizedProductId?.isEmpty == true ? null : normalizedProductId,
      createdAt: now,
      deliveryStatus: MessageModel.statusSent,
    );
  }

  // ============================================================
  // MARK INCOMING MESSAGES AS DELIVERED
  // ============================================================

  /// Gọi khi ứng dụng phía người nhận nhận được các message mới.
  ///
  /// Đây là xác nhận từ client đã nhận dữ liệu Firestore,
  /// không phải xác nhận FCM đã được hệ điều hành chuyển phát.
  Future<void> markIncomingMessagesAsDelivered(String conversationId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    final normalizedId = conversationId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError('conversationId không hợp lệ.');
    }

    final conversationRef = _conversation(normalizedId);
    final conversationSnapshot = await conversationRef.get();

    if (!conversationSnapshot.exists) {
      throw StateError('Cuộc trò chuyện không tồn tại.');
    }

    final conversationData = conversationSnapshot.data();

    if (conversationData == null) {
      throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
    }

    final currentType = _resolveCurrentUserType(conversationData, user.uid);

    final incomingTypes = _incomingSenderTypes(currentType);

    while (true) {
      final query = _messages(normalizedId)
          .where('senderType', whereIn: incomingTypes)
          .where('deliveredAt', isNull: true)
          .where('readAt', isNull: true)
          .limit(maxBatchSize);

      final snapshot = await query.get();

      if (snapshot.docs.isEmpty) break;

      final batch = _firestore.batch();

      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {
          'deliveryStatus': MessageModel.statusDelivered,
          'deliveredAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (snapshot.docs.length < maxBatchSize) break;
    }
  }

  // ============================================================
  // MARK INCOMING MESSAGES AS READ
  // ============================================================

  Future<void> markIncomingMessagesAsRead(String conversationId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    final normalizedId = conversationId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError('conversationId không hợp lệ.');
    }

    final conversationRef = _conversation(normalizedId);
    final conversationSnapshot = await conversationRef.get();

    if (!conversationSnapshot.exists) {
      throw StateError('Cuộc trò chuyện không tồn tại.');
    }

    final conversationData = conversationSnapshot.data();

    if (conversationData == null) {
      throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
    }

    final currentType = _resolveCurrentUserType(conversationData, user.uid);

    final incomingTypes = _incomingSenderTypes(currentType);

    // Mốc thời gian của tin nhắn đến mới nhất đã được đánh dấu READ.
    DateTime? latestReadIncomingAt;

    // Đánh dấu READ theo từng batch để tránh vượt giới hạn Firestore.
    while (true) {
      final query = _messages(normalizedId)
          .where('senderType', whereIn: incomingTypes)
          .where('readAt', isNull: true)
          .limit(maxBatchSize);

      final snapshot = await query.get();

      if (snapshot.docs.isEmpty) break;

      final batch = _firestore.batch();

      for (final doc in snapshot.docs) {
        final data = doc.data();

        final createdAt = _parseFirestoreDate(data['createdAt']);

        if (createdAt != null &&
            (latestReadIncomingAt == null || createdAt.isAfter(latestReadIncomingAt))) {
          latestReadIncomingAt = createdAt;
        }

        batch.update(doc.reference, {
          'deliveryStatus': MessageModel.statusRead,
          'deliveredAt': FieldValue.serverTimestamp(),
          'readAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (snapshot.docs.length < maxBatchSize) break;
    }

    // Chỉ reset counter nếu không có tin nhắn đến mới hơn
    // mốc tin nhắn đã được đánh dấu READ.
    //
    // Transaction đọc và ghi cùng conversation document.
    // Nếu Cloud Function cập nhật document đồng thời,
    // Firestore sẽ xử lý xung đột và retry transaction.
    await _firestore.runTransaction((transaction) async {
      final latestSnapshot = await transaction.get(conversationRef);

      if (!latestSnapshot.exists) {
        throw StateError('Cuộc trò chuyện không còn tồn tại.');
      }

      final latestData = latestSnapshot.data();

      if (latestData == null) {
        throw StateError('Dữ liệu cuộc trò chuyện không hợp lệ.');
      }

      final lastSenderType = (latestData['lastSenderType'] ?? '').toString().trim().toUpperCase();

      final lastMessageAt = _parseFirestoreDate(latestData['lastMessageAt']);

      final latestMessageIsIncoming = incomingTypes.contains(lastSenderType);

      final hasNewerIncomingMessage =
          latestMessageIsIncoming &&
          (latestReadIncomingAt == null ||
              lastMessageAt == null ||
              lastMessageAt.isAfter(latestReadIncomingAt));

      if (hasNewerIncomingMessage) {
        // Có tin nhắn mới chưa được xác nhận đã đọc.
        // Không reset counter để tránh mất unread.
        return;
      }

      final unreadField = currentType == MessageModel.senderCustomer
          ? 'customerUnreadCount'
          : 'sellerUnreadCount';

      transaction.update(conversationRef, {
        unreadField: 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ============================================================
  // DELETE / RECALL MESSAGE
  // ============================================================

  /// Thu hồi tin nhắn của chính người gửi.
  ///
  /// Dùng soft delete để giữ lịch sử hội thoại và tránh mất
  /// dữ liệu liên quan đến reply hoặc đồng bộ realtime.
  Future<void> deleteMessage({required String conversationId, required String messageId}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Bạn cần đăng nhập.');
    }

    final normalizedConversationId = conversationId.trim();
    final normalizedMessageId = messageId.trim();

    if (normalizedConversationId.isEmpty || normalizedMessageId.isEmpty) {
      throw ArgumentError('Thông tin tin nhắn không hợp lệ.');
    }

    final conversationRef = _conversation(normalizedConversationId);

    final messageRef = _messages(normalizedConversationId).doc(normalizedMessageId);

    await _firestore.runTransaction((transaction) async {
      final conversationSnapshot = await transaction.get(conversationRef);

      final messageSnapshot = await transaction.get(messageRef);

      if (!conversationSnapshot.exists) {
        throw StateError('Cuộc trò chuyện không tồn tại.');
      }

      if (!messageSnapshot.exists) {
        throw StateError('Tin nhắn không tồn tại.');
      }

      final conversationData = conversationSnapshot.data();
      final messageData = messageSnapshot.data();

      if (conversationData == null || messageData == null) {
        throw StateError('Dữ liệu tin nhắn không hợp lệ.');
      }

      _resolveCurrentUserType(conversationData, user.uid);

      final senderId = (messageData['senderId'] ?? '').toString();

      if (senderId != user.uid) {
        throw StateError('Bạn chỉ có thể thu hồi tin nhắn do chính mình gửi.');
      }

      if (messageData['deletedAt'] != null) {
        return;
      }

      transaction.update(messageRef, {
        'content': 'Tin nhắn đã được thu hồi',
        'productId': null,
        'suggestedProductIds': <String>[],
        'productCards': <Map<String, dynamic>>[],
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': user.uid,
      });

      // Cập nhật preview nếu tin nhắn bị thu hồi là tin nhắn cuối.
      final lastSenderType = (conversationData['lastSenderType'] ?? '').toString().toUpperCase();

      final lastMessage = (conversationData['lastMessage'] ?? '').toString();

      final originalContent = (messageData['content'] ?? '').toString();

      if (lastSenderType == (messageData['senderType'] ?? '').toString().toUpperCase() &&
          lastMessage == originalContent) {
        transaction.update(conversationRef, {
          'lastMessage': 'Tin nhắn đã được thu hồi',
          'lastMessageType': MessageModel.typeText,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  DateTime? _parseFirestoreDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
