import 'dart:async';

import 'package:get/get.dart';

import 'package:shop_app/features/chat/models/conversation_model.dart';
import 'package:shop_app/features/chat/models/message_model.dart';
import 'package:shop_app/features/chat/repositories/conversation_repository.dart';
import 'package:shop_app/features/chat/repositories/message_repository.dart';
import 'package:shop_app/features/chat/services/chat_ai_service.dart';

class ChatController extends GetxController {
  ChatController({
    ConversationRepository? conversationRepository,
    MessageRepository? messageRepository,
    ChatAiService? chatAiService,
  }) : _conversationRepository = conversationRepository ?? ConversationRepository(),
       _messageRepository = messageRepository ?? MessageRepository(),
       _chatAiService = chatAiService ?? ChatAiService();

  static ChatController get instance => Get.find<ChatController>();

  final ConversationRepository _conversationRepository;
  final MessageRepository _messageRepository;
  final ChatAiService _chatAiService;

  // ============================================================
  // INBOX - CUSTOMER
  // ============================================================

  final RxList<ConversationModel> customerConversations = <ConversationModel>[].obs;

  final RxBool isLoadingCustomerInbox = false.obs;
  final RxString customerInboxError = ''.obs;

  StreamSubscription<List<ConversationModel>>? _customerInboxSubscription;

  // ============================================================
  // INBOX - SELLER
  // ============================================================

  final RxList<ConversationModel> sellerConversations = <ConversationModel>[].obs;

  final RxBool isLoadingSellerInbox = false.obs;
  final RxString sellerInboxError = ''.obs;

  StreamSubscription<List<ConversationModel>>? _sellerInboxSubscription;

  // Giữ biến này vì các chức năng AI đang sử dụng.
  int _aiActionGeneration = 0;

  // ============================================================
  // CURRENT CONVERSATION
  // ============================================================

  final Rxn<ConversationModel> currentConversation = Rxn<ConversationModel>();

  final RxBool isLoadingConversation = false.obs;
  final RxString conversationError = ''.obs;

  StreamSubscription<ConversationModel?>? _conversationSubscription;

  // ============================================================
  // MESSAGES
  // ============================================================

  final RxList<MessageModel> messages = <MessageModel>[].obs;

  final RxBool isLoadingMessages = false.obs;
  final RxBool isLoadingMoreMessages = false.obs;
  final RxBool isSendingMessage = false.obs;

  final RxBool hasMoreMessages = true.obs;
  final RxString messageError = ''.obs;
  Future<void> _receiptQueue = Future<void>.value();
  dynamic _lastDocument;

  StreamSubscription<List<MessageModel>>? _messageSubscription;

  final Set<String> _markReadInProgress = {};
  final Set<String> _markReadPending = {};

  int _conversationBindingGeneration = 0;

  String _bindingConversationId = '';

  // ============================================================
  // AI CONTROL
  // ============================================================

  final RxBool isUpdatingAI = false.obs;

  final RxString aiActionError = ''.obs;

  // ============================================================
  // DERIVED STATE
  // ============================================================

  String get currentConversationId => currentConversation.value?.id ?? '';

  String get aiStatus => currentConversation.value?.aiStatus ?? '';

  bool get isAIActive => aiStatus == ConversationModel.aiActive;

  bool get isSellerHandling => aiStatus == ConversationModel.sellerHandling;

  bool get isAIPaused => aiStatus == ConversationModel.aiPaused;

  int get customerUnreadCount => currentConversation.value?.customerUnreadCount ?? 0;

  int get sellerUnreadCount => currentConversation.value?.sellerUnreadCount ?? 0;

  int get totalCustomerUnreadCount {
    return customerConversations.fold<int>(
      0,
      (total, conversation) => total + conversation.customerUnreadCount,
    );
  }

  int get totalSellerUnreadCount {
    return sellerConversations.fold<int>(
      0,
      (total, conversation) => total + conversation.sellerUnreadCount,
    );
  }

  // ============================================================
  // AI CONTROL ACTIONS
  // ============================================================

  Future<bool> requestSellerSupport() {
    return _runAIAction(_chatAiService.requestSeller);
  }

  Future<bool> finishSellerHandling() {
    return _runAIAction(_chatAiService.finishSellerHandling);
  }

  Future<bool> pauseAI() {
    return _runAIAction(_chatAiService.pauseAI);
  }

  Future<bool> resumeAI() {
    return _runAIAction(_chatAiService.resumeAI);
  }

  Future<bool> _runAIAction(Future<void> Function(String conversationId) action) async {
    final conversationId = currentConversationId;

    if (conversationId.isEmpty || isUpdatingAI.value) {
      return false;
    }

    final generation = ++_aiActionGeneration;

    isUpdatingAI.value = true;
    aiActionError.value = '';

    try {
      await action(conversationId);

      // Không cập nhật kết quả nếu người dùng đã chuyển cuộc trò chuyện.
      if (generation != _aiActionGeneration || currentConversationId != conversationId) {
        return false;
      }

      return true;
    } catch (error) {
      if (generation == _aiActionGeneration && currentConversationId == conversationId) {
        aiActionError.value = error.toString().replaceFirst('Exception: ', '');
      }

      return false;
    } finally {
      // Chỉ thao tác mới nhất được phép thay đổi trạng thái loading.
      if (generation == _aiActionGeneration) {
        isUpdatingAI.value = false;
      }
    }
  }

  // ============================================================
  // INBOX - CUSTOMER
  // ============================================================

  Future<void> watchCustomerInbox() async {
    if (_customerInboxSubscription != null) return;

    isLoadingCustomerInbox.value = true;
    customerInboxError.value = '';

    try {
      _customerInboxSubscription = _conversationRepository.watchCustomerConversations().listen(
        (items) {
          customerConversations.assignAll(items);
          isLoadingCustomerInbox.value = false;
          customerInboxError.value = '';
        },
        onError: (error) {
          isLoadingCustomerInbox.value = false;
          customerInboxError.value = error.toString();

          _customerInboxSubscription = null;
        },
        onDone: () {
          _customerInboxSubscription = null;
        },
      );
    } catch (error) {
      isLoadingCustomerInbox.value = false;
      customerInboxError.value = error.toString();
      _customerInboxSubscription = null;
    }
  }

  // ============================================================
  // INBOX - SELLER
  // ============================================================

  Future<void> watchSellerInbox() async {
    if (_sellerInboxSubscription != null) return;

    isLoadingSellerInbox.value = true;
    sellerInboxError.value = '';

    try {
      _sellerInboxSubscription = _conversationRepository.watchSellerConversations().listen(
        (items) {
          sellerConversations.assignAll(items);
          isLoadingSellerInbox.value = false;
          sellerInboxError.value = '';
        },
        onError: (error) {
          isLoadingSellerInbox.value = false;
          sellerInboxError.value = error.toString();

          _sellerInboxSubscription = null;
        },
        onDone: () {
          _sellerInboxSubscription = null;
        },
      );
    } catch (error) {
      isLoadingSellerInbox.value = false;
      sellerInboxError.value = error.toString();
      _sellerInboxSubscription = null;
    }
  }

  // ============================================================
  // CREATE OR OPEN CONVERSATION
  // ============================================================

  Future<ConversationModel?> openConversation({required String productId}) async {
    try {
      conversationError.value = '';

      final conversation = await _conversationRepository.getOrCreateConversation(
        productId: productId,
      );

      await bindConversation(conversation.id);

      return conversation;
    } catch (error) {
      conversationError.value = error.toString();
      return null;
    }
  }

  Future<ConversationModel?> openConversationByShop({required String shopId}) async {
    try {
      conversationError.value = '';

      final conversation = await _conversationRepository.getOrCreateConversationByShop(
        shopId: shopId,
      );

      await bindConversation(conversation.id);

      return conversation;
    } catch (error) {
      conversationError.value = error.toString();
      return null;
    }
  }

  // ============================================================
  // BIND CURRENT CONVERSATION
  // ============================================================

  Future<void> bindConversation(String conversationId) async {
    final normalizedId = conversationId.trim();

    if (normalizedId.isEmpty) {
      conversationError.value = 'Conversation ID không hợp lệ.';
      return;
    }

    final generation = ++_conversationBindingGeneration;

    _bindingConversationId = normalizedId;

    _aiActionGeneration++;
    isUpdatingAI.value = false;
    aiActionError.value = '';

    await _cancelConversationSubscriptions();

    if (generation != _conversationBindingGeneration) {
      return;
    }

    isLoadingConversation.value = true;
    isLoadingMessages.value = true;

    conversationError.value = '';
    messageError.value = '';

    messages.clear();
    _lastDocument = null;
    hasMoreMessages.value = true;

    try {
      final conversation = await _conversationRepository.getConversation(normalizedId);

      if (generation != _conversationBindingGeneration) {
        return;
      }

      if (conversation == null) {
        throw StateError('Không tìm thấy cuộc trò chuyện.');
      }

      currentConversation.value = conversation;

      _conversationSubscription = _conversationRepository
          .watchConversation(normalizedId)
          .listen(
            (updatedConversation) {
              if (generation != _conversationBindingGeneration) return;

              if (updatedConversation != null) {
                currentConversation.value = updatedConversation;
              }
            },
            onError: (error) {
              if (generation == _conversationBindingGeneration) {
                conversationError.value = error.toString();
              }
            },
          );

      isLoadingConversation.value = false;

      await loadInitialMessages(normalizedId, bindingGeneration: generation);

      if (generation != _conversationBindingGeneration) {
        return;
      }

      _messageSubscription = _messageRepository
          .watchMessages(normalizedId, limit: 30)
          .listen(
            (latestMessages) {
              if (generation != _conversationBindingGeneration) return;

              _mergeLatestMessages(latestMessages);
              messageError.value = '';

              // Có snapshot mới khi chat đang mở:
              // đánh dấu các tin nhắn đến là READ.
              unawaited(markConversationAsRead(conversationId: normalizedId));
            },
            onError: (error) {
              if (generation == _conversationBindingGeneration) {
                messageError.value = error.toString();
              }
            },
          );

      // Đánh dấu các tin nhắn chưa đọc ngay khi mở chat.
      unawaited(markConversationAsRead(conversationId: normalizedId));
    } catch (error) {
      if (generation == _conversationBindingGeneration) {
        isLoadingConversation.value = false;
        isLoadingMessages.value = false;
        conversationError.value = error.toString();
      }
    }
  }

  // ============================================================
  // INITIAL MESSAGE PAGE
  // ============================================================

  Future<void> loadInitialMessages(String conversationId, {int? bindingGeneration}) async {
    if (conversationId.trim().isEmpty) return;

    isLoadingMessages.value = true;
    messageError.value = '';

    try {
      final page = await _messageRepository.fetchMessages(conversationId, limit: 30);

      if (bindingGeneration != null && bindingGeneration != _conversationBindingGeneration) {
        return;
      }

      _lastDocument = page.lastDocument;
      hasMoreMessages.value = page.hasMore;

      messages.assignAll(_sortAscending(page.messages));
    } catch (error) {
      messageError.value = error.toString();
    } finally {
      if (bindingGeneration == null || bindingGeneration == _conversationBindingGeneration) {
        isLoadingMessages.value = false;
      }
    }
  }

  // ============================================================
  // LOAD OLDER MESSAGES
  // ============================================================

  Future<void> loadMoreMessages() async {
    final conversationId = currentConversationId;

    if (conversationId.isEmpty ||
        isLoadingMoreMessages.value ||
        !hasMoreMessages.value ||
        _lastDocument == null) {
      return;
    }

    isLoadingMoreMessages.value = true;
    messageError.value = '';

    try {
      final page = await _messageRepository.fetchMessages(
        conversationId,
        startAfter: _lastDocument,
        limit: 30,
      );

      _lastDocument = page.lastDocument;
      hasMoreMessages.value = page.hasMore;

      if (page.messages.isNotEmpty) {
        final existingIds = messages.map((item) => item.id).toSet();

        final olderMessages = page.messages
            .where((item) => !existingIds.contains(item.id))
            .toList();

        messages.insertAll(0, _sortAscending(olderMessages));
      }
    } catch (error) {
      messageError.value = error.toString();
    } finally {
      isLoadingMoreMessages.value = false;
    }
  }

  // ============================================================
  // SEND TEXT MESSAGE
  // ============================================================

  Future<MessageModel?> sendTextMessage({
    required String content,
    String? productId,
    String? replyToMessageId,
  }) async {
    final conversationId = currentConversationId;
    final trimmedContent = content.trim();

    if (conversationId.isEmpty) {
      messageError.value = 'Chưa chọn cuộc trò chuyện.';
      return null;
    }

    if (trimmedContent.isEmpty) return null;

    if (isSendingMessage.value) return null;

    isSendingMessage.value = true;
    messageError.value = '';

    try {
      final sentMessage = await _messageRepository.sendTextMessage(
        conversationId: conversationId,
        content: trimmedContent,
        productId: productId,
        replyToMessageId: replyToMessageId,
      );

      _upsertMessage(sentMessage);

      return sentMessage;
    } catch (error) {
      messageError.value = error.toString();
      return null;
    } finally {
      isSendingMessage.value = false;
    }
  }

  // ============================================================
  // MESSAGE RECEIPTS
  // ============================================================

  Future<void> markConversationAsRead({String? conversationId}) async {
    final targetId = (conversationId ?? currentConversationId).trim();

    if (targetId.isEmpty || targetId != currentConversationId) {
      return;
    }

    // Nếu đang xử lý READ cho conversation này,
    // ghi nhận yêu cầu mới để xử lý tiếp sau đó.
    if (!_markReadInProgress.add(targetId)) {
      _markReadPending.add(targetId);
      return;
    }

    try {
      do {
        _markReadPending.remove(targetId);

        // Không tiếp tục nếu người dùng đã chuyển conversation.
        if (targetId != currentConversationId) {
          break;
        }

        await _messageRepository.markIncomingMessagesAsRead(targetId);
      } while (_markReadPending.contains(targetId) && targetId == currentConversationId);
    } catch (error) {
      if (targetId == currentConversationId) {
        messageError.value = error.toString();
      }
    } finally {
      _markReadInProgress.remove(targetId);
      _markReadPending.remove(targetId);
    }
  }

  // Hide Conversation

  Future<bool> hideConversation(ConversationModel conversation) async {
    try {
      await _conversationRepository.hideConversationForCurrentUser(conversation.id);

      customerConversations.removeWhere((item) => item.id == conversation.id);
      sellerConversations.removeWhere((item) => item.id == conversation.id);

      return true;
    } catch (error) {
      messageError.value = error.toString().replaceFirst('Exception: ', '');
      return false;
    }
  }

  // ============================================================
  // DELETE MESSAGE
  // ============================================================

  Future<bool> deleteMessage(MessageModel message) async {
    final conversationId = currentConversationId;

    if (conversationId.isEmpty) return false;

    try {
      await _messageRepository.deleteMessage(conversationId: conversationId, messageId: message.id);

      return true;
    } catch (error) {
      messageError.value = error.toString();
      return false;
    }
  }

  // ============================================================
  // MERGE REALTIME MESSAGES
  // ============================================================

  void _mergeLatestMessages(List<MessageModel> latestMessages) {
    for (final message in latestMessages) {
      _upsertMessage(message);
    }
  }

  void _upsertMessage(MessageModel message) {
    final index = messages.indexWhere((item) => item.id == message.id);

    if (index >= 0) {
      messages[index] = message;
    } else {
      messages.add(message);
    }

    final sorted = _sortAscending(messages.toList());
    messages.assignAll(sorted);
  }

  // ============================================================
  // SORT MESSAGES
  // ============================================================

  List<MessageModel> _sortAscending(List<MessageModel> items) {
    final result = List<MessageModel>.from(items);

    result.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;

      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return -1;
      if (bDate == null) return 1;

      return aDate.compareTo(bDate);
    });

    return result;
  }

  // ============================================================
  // CLEAR CURRENT CONVERSATION
  // ============================================================

  Future<void> clearCurrentConversation({String? expectedConversationId}) async {
    if (expectedConversationId != null && _bindingConversationId != expectedConversationId) {
      return;
    }

    final generation = ++_conversationBindingGeneration;

    await _cancelConversationSubscriptions();

    // Một conversation mới có thể đã được bind trong lúc chờ cancel.
    if (generation != _conversationBindingGeneration) {
      return;
    }

    if (expectedConversationId != null && _bindingConversationId != expectedConversationId) {
      return;
    }

    _bindingConversationId = '';

    currentConversation.value = null;
    messages.clear();

    _lastDocument = null;

    hasMoreMessages.value = true;

    isLoadingConversation.value = false;
    isLoadingMessages.value = false;
    isLoadingMoreMessages.value = false;
    isSendingMessage.value = false;

    conversationError.value = '';
    messageError.value = '';

    _markReadInProgress.clear();
    _markReadPending.clear();

    _aiActionGeneration++;
    isUpdatingAI.value = false;
    aiActionError.value = '';
  }

  Future<void> _cancelConversationSubscriptions() async {
    await _conversationSubscription?.cancel();
    await _messageSubscription?.cancel();

    _conversationSubscription = null;
    _messageSubscription = null;
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void onClose() {
    _customerInboxSubscription?.cancel();
    _sellerInboxSubscription?.cancel();

    _conversationSubscription?.cancel();
    _messageSubscription?.cancel();

    super.onClose();
  }
}
