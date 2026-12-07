import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'package:shop_app/features/customer/models/ai/customer_ai_conversation_model.dart';
import 'package:shop_app/features/customer/models/ai/customer_ai_message_model.dart';

class CustomerAIRepository {
  CustomerAIRepository({FirebaseFirestore? firestore, FirebaseFunctions? functions})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('CustomerAIConversations');

  Stream<List<CustomerAIConversation>> watchConversations({required String customerId}) {
    return _conversations
        .where('customerId', isEqualTo: customerId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(CustomerAIConversation.fromDocument).toList());
  }

  Stream<List<CustomerAIMessage>> watchMessages(String conversationId) {
    return _conversations
        .doc(conversationId)
        .collection('Messages')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs.map(CustomerAIMessage.fromDocument).toList());
  }

  Future<Map<String, dynamic>> sendMessage({
    required String message,
    required String clientMessageId,
    String? conversationId,
  }) async {
    final callable = _functions.httpsCallable(
      'sendCustomerAIMessage',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
    );

    final result = await callable.call({
      'conversationId': conversationId,
      'message': message,
      'clientMessageId': clientMessageId,
    });

    final data = Map<String, dynamic>.from(result.data as Map);

    if (data['success'] != true) {
      throw StateError('Không thể nhận câu trả lời từ Trợ lý AI.');
    }

    return data;
  }
}
