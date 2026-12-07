import 'package:cloud_firestore/cloud_firestore.dart';

class SellerAIMessage {
  const SellerAIMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.status,
    this.model,
    this.intent,
  });

  final String id;
  final String role;
  final String content;
  final DateTime? createdAt;
  final String? status;
  final String? model;
  final String? intent;

  bool get isUser => role.toUpperCase() == 'USER';

  factory SellerAIMessage.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final timestamp = data['createdAt'];

    return SellerAIMessage(
      id: document.id,
      role: (data['role'] ?? 'ASSISTANT').toString(),
      content: (data['content'] ?? '').toString(),
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      status: data['status']?.toString(),
      model: data['model']?.toString(),
      intent: data['intent']?.toString(),
    );
  }
}
