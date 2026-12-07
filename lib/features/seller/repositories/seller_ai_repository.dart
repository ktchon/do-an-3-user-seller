import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'package:shop_app/features/seller/models/seller_ai_conversation_model.dart';
import 'package:shop_app/features/seller/models/seller_ai_message_model.dart';

class SellerAIRepository {
  SellerAIRepository({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('SellerAIConversations');

  Stream<List<SellerAIConversation>> watchConversations({
    required String sellerId,
    required String shopId,
  }) {
    return _conversations
        .where('sellerId', isEqualTo: sellerId)
        .where('shopId', isEqualTo: shopId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(SellerAIConversation.fromDocument).toList());
  }

  Stream<List<SellerAIMessage>> watchMessages(String conversationId) {
    return _conversations
        .doc(conversationId)
        .collection('Messages')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs.map(SellerAIMessage.fromDocument).toList();

          // Sắp xếp tăng dần theo thời gian.
          // Nếu hai tin nhắn có cùng thời gian:
          // USER luôn đứng trước ASSISTANT.
          items.sort((a, b) {
            final aTime = a.createdAt;
            final bTime = b.createdAt;

            if (aTime != null && bTime != null) {
              final timeCompare = aTime.compareTo(bTime);
              if (timeCompare != 0) return timeCompare;
            } else if (aTime == null && bTime != null) {
              return -1;
            } else if (aTime != null && bTime == null) {
              return 1;
            }

            if (a.isUser != b.isUser) {
              return a.isUser ? -1 : 1;
            }

            return a.id.compareTo(b.id);
          });

          return items;
        });
  }

  Future<Map<String, dynamic>> sendMessage({
    required String shopId,
    required String message,
    required Map<String, dynamic> businessContext,
    String? conversationId,
    required String clientMessageId,
  }) async {
    final callable = _functions.httpsCallable(
      'sendSellerAIMessage',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
    );

    final result = await callable.call({
      'shopId': shopId,
      'conversationId': conversationId,
      'message': message,
      'clientMessageId': clientMessageId,
      'businessContext': businessContext,
    });

    final data = Map<String, dynamic>.from(result.data as Map);

    if (data['success'] != true) {
      throw StateError('Không thể nhận câu trả lời từ Trợ lý AI.');
    }

    return data;
  }
}
