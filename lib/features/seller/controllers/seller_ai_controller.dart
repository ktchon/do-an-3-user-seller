import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/seller/models/seller_ai_conversation_model.dart';
import 'package:shop_app/features/seller/models/seller_ai_message_model.dart';
import 'package:shop_app/features/seller/repositories/seller_ai_repository.dart';
import 'package:shop_app/features/seller/services/seller_business_analytics_service.dart';

class SellerAIController extends GetxController {
  SellerAIController({
    SellerAIRepository? repository,
    SellerBusinessAnalyticsService? analyticsService,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _repository = repository ?? SellerAIRepository(),
       _analyticsService = analyticsService ?? SellerBusinessAnalyticsService(),
       _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final SellerAIRepository _repository;
  final SellerBusinessAnalyticsService _analyticsService;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  final TextEditingController textController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final RxString shopId = ''.obs;
  final RxString sellerId = ''.obs;
  final RxnString currentConversationId = RxnString();

  final RxList<SellerAIMessage> messages = <SellerAIMessage>[].obs;
  final RxList<SellerAIConversation> conversations = <SellerAIConversation>[].obs;

  final RxBool isInitializing = true.obs;
  final RxBool isSending = false.obs;
  final RxBool isLoadingMessages = false.obs;

  final RxString errorMessage = ''.obs;

  StreamSubscription<List<SellerAIConversation>>? _conversationSubscription;

  StreamSubscription<List<SellerAIMessage>>? _messageSubscription;

  static const List<String> suggestedQuestions = [
    'Doanh thu và số đơn hàng của tôi trong 30 ngày qua như thế nào?',
    'Sản phẩm nào đang bán chạy nhất?',
    'Tôi cần chú ý những sản phẩm nào sắp hết hàng?',
  ];

  @override
  void onInit() {
    super.onInit();
    initialize();
  }

  Future<void> initialize() async {
    try {
      isInitializing.value = true;
      errorMessage.value = '';

      final user = _auth.currentUser;

      if (user == null) {
        throw StateError('Bạn cần đăng nhập để sử dụng Trợ lý AI.');
      }

      sellerId.value = user.uid;

      final shopSnapshot = await _firestore
          .collection('Shops')
          .where('ownerId', isEqualTo: user.uid)
          .where('status', isEqualTo: 'ACTIVE')
          .limit(2)
          .get();

      if (shopSnapshot.docs.isEmpty) {
        throw StateError('Không tìm thấy cửa hàng đang hoạt động.');
      }

      if (shopSnapshot.docs.length > 1) {
        throw StateError(
          'Tài khoản có nhiều cửa hàng đang hoạt động. '
          'Chưa thể xác định cửa hàng cần phân tích.',
        );
      }

      shopId.value = shopSnapshot.docs.first.id;

      _watchConversations();
    } catch (error) {
      errorMessage.value = _readableError(error);
    } finally {
      isInitializing.value = false;
    }
  }

  void _watchConversations() {
    _conversationSubscription?.cancel();

    _conversationSubscription = _repository
        .watchConversations(sellerId: sellerId.value, shopId: shopId.value)
        .listen(
          (items) {
            conversations.assignAll(items);
          },
          onError: (error) {
            errorMessage.value = _readableError(error);
          },
        );
  }

  void _watchMessages(String conversationId) {
    _messageSubscription?.cancel();

    isLoadingMessages.value = true;

    _messageSubscription = _repository
        .watchMessages(conversationId)
        .listen(
          (items) {
            if (currentConversationId.value != conversationId) return;

            messages.assignAll(items);
            isLoadingMessages.value = false;
            _scrollToLatestMessage();
          },
          onError: (error) {
            if (currentConversationId.value != conversationId) return;

            isLoadingMessages.value = false;
            errorMessage.value = _readableError(error);
          },
        );
  }

  void openConversation(String conversationId) {
    final normalizedId = conversationId.trim();

    if (normalizedId.isEmpty) return;

    currentConversationId.value = normalizedId;
    messages.clear();
    errorMessage.value = '';

    _watchMessages(normalizedId);
  }

  void startNewConversation() {
    _messageSubscription?.cancel();
    _messageSubscription = null;

    currentConversationId.value = null;
    messages.clear();
    errorMessage.value = '';
    textController.clear();
  }

  Future<void> sendMessage([String? value]) async {
    final question = (value ?? textController.text).trim();

    if (question.isEmpty || isSending.value) return;

    if (question.length > 2000) {
      errorMessage.value = 'Câu hỏi không được vượt quá 2.000 ký tự.';
      return;
    }

    if (shopId.value.isEmpty || sellerId.value.isEmpty) {
      errorMessage.value = 'Chưa xác định được cửa hàng của bạn.';
      return;
    }

    final previousConversationId = currentConversationId.value;

    try {
      isSending.value = true;
      errorMessage.value = '';

      textController.clear();

      // Luôn lấy dữ liệu Dashboard mới nhất trước khi gửi câu hỏi.
      final businessContext = await _analyticsService.loadContext(rangeDays: 30);

      final clientMessageId = DateTime.now().microsecondsSinceEpoch.toString();

      final result = await _repository.sendMessage(
        shopId: shopId.value,
        conversationId: previousConversationId,
        message: question,
        clientMessageId: clientMessageId,
        businessContext: businessContext.toJson(),
      );

      final returnedConversationId = (result['conversationId'] ?? '').toString();

      if (returnedConversationId.isEmpty) {
        throw StateError('Server không trả về conversationId.');
      }

      if (currentConversationId.value != returnedConversationId) {
        currentConversationId.value = returnedConversationId;
        messages.clear();
        _watchMessages(returnedConversationId);
      }

      _scrollToLatestMessage();
    } catch (error) {
      // Khôi phục câu hỏi để Seller không phải nhập lại.
      if (textController.text.trim().isEmpty) {
        textController.text = question;
        textController.selection = TextSelection.collapsed(offset: question.length);
      }

      errorMessage.value = _readableError(error);
    } finally {
      isSending.value = false;
    }
  }

  void _scrollToLatestMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;

      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String _readableError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');

    if (message.contains('permission-denied')) {
      return 'Bạn không có quyền truy cập dữ liệu cửa hàng này.';
    }

    if (message.contains('unauthenticated')) {
      return 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    }

    if (message.contains('unavailable')) {
      return 'Không thể kết nối máy chủ. Vui lòng thử lại.';
    }

    return message;
  }

  @override
  void onClose() {
    _conversationSubscription?.cancel();
    _messageSubscription?.cancel();

    textController.dispose();
    scrollController.dispose();

    super.onClose();
  }
}
