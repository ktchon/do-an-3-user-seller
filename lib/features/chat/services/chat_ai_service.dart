import 'package:cloud_functions/cloud_functions.dart';

class ChatAiService {
  ChatAiService({FirebaseFunctions? functions})
    : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  Future<void> requestSeller(String conversationId) async {
    await _call('requestSeller', conversationId);
  }

  Future<void> finishSellerHandling(String conversationId) async {
    await _call('finishSellerHandling', conversationId);
  }

  Future<void> pauseAI(String conversationId) async {
    await _call('pauseConversationAI', conversationId);
  }

  Future<void> resumeAI(String conversationId) async {
    await _call('resumeConversationAI', conversationId);
  }

  Future<void> _call(String functionName, String conversationId) async {
    final id = conversationId.trim();

    if (id.isEmpty) {
      throw ArgumentError('conversationId không được để trống.');
    }

    final callable = _functions.httpsCallable(functionName);

    final result = await callable.call({'conversationId': id});

    if (result.data is! Map || result.data['success'] != true) {
      throw Exception('Không thể thực hiện thao tác $functionName.');
    }
  }
}
