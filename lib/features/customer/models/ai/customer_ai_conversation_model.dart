import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerAIConversation {
  const CustomerAIConversation({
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

  factory CustomerAIConversation.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final timestamp = data['updatedAt'];

    return CustomerAIConversation(
      id: document.id,
      title: (data['title'] ?? 'Cuộc trò chuyện mới').toString(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
      updatedAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
