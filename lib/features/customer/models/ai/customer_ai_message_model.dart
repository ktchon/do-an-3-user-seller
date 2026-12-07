import 'package:cloud_firestore/cloud_firestore.dart';

class CustomerAIMessage {
  const CustomerAIMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.productIds,
    required this.createdAt,
    this.status,
    this.model,
    this.intent,
  });

  final String id;
  final String role;
  final String content;
  final List<String> productIds;
  final DateTime? createdAt;
  final String? status;
  final String? model;
  final String? intent;

  bool get isUser => role.toUpperCase() == 'USER';

  factory CustomerAIMessage.fromDocument(QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    final timestamp = data['createdAt'];
    final rawProductIds = data['productIds'];

    return CustomerAIMessage(
      id: document.id,
      role: (data['role'] ?? 'ASSISTANT').toString(),
      content: (data['content'] ?? '').toString(),
      productIds: rawProductIds is List
          ? rawProductIds.map((item) => item.toString()).toList()
          : const [],
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      status: data['status']?.toString(),
      model: data['model']?.toString(),
      intent: data['intent']?.toString(),
    );
  }
}
