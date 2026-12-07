import 'package:cloud_firestore/cloud_firestore.dart';

class SellerAIConversation {
  const SellerAIConversation({
    required this.id,
    required this.title,
    required this.lastMessage,
    required this.messageCount,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String lastMessage;
  final int messageCount;
  final DateTime? updatedAt;

  factory SellerAIConversation.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final timestamp = data['updatedAt'];

    return SellerAIConversation(
      id: document.id,
      title: (data['title'] ?? 'Cuộc trò chuyện mới').toString(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
      updatedAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
