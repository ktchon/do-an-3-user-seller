import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/ai/customer_ai_repository.dart';
import 'package:shop_app/data/products/product_repository.dart';
import 'package:shop_app/features/customer/controllers/products/product_controller.dart';
import 'package:shop_app/features/customer/models/ai/customer_ai_conversation_model.dart';
import 'package:shop_app/features/customer/models/ai/customer_ai_message_model.dart';
import 'package:shop_app/features/customer/models/product_model.dart';

class CustomerAIController extends GetxController {
  CustomerAIController({
    CustomerAIRepository? repository,
    ProductRepository? productRepository,
    FirebaseAuth? auth,
  }) : _repository = repository ?? CustomerAIRepository(),
       _providedProductRepository = productRepository,
       _auth = auth ?? FirebaseAuth.instance;

  final CustomerAIRepository _repository;
  final ProductRepository? _providedProductRepository;
  final FirebaseAuth _auth;

  ProductRepository? _productRepository;

  /// Chỉ lấy repository khi thực sự cần sử dụng.
  /// Ưu tiên instance được truyền vào, sau đó đến instance đã đăng ký
  /// trong GetX, cuối cùng mới sử dụng singleton hiện có.
  ProductRepository get productRepository {
    return _productRepository ??= _providedProductRepository ?? ProductRepository.instance;
  }

  final TextEditingController textController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final RxString customerId = ''.obs;
  final RxnString currentConversationId = RxnString();

  final RxList<CustomerAIMessage> messages = <CustomerAIMessage>[].obs;
  final RxList<CustomerAIConversation> conversations = <CustomerAIConversation>[].obs;

  final RxMap<String, ProductModel> productsById = <String, ProductModel>{}.obs;

  final RxBool isInitializing = true.obs;
  final RxBool isSending = false.obs;
  final RxBool isLoadingMessages = false.obs;

  final RxString errorMessage = ''.obs;

  StreamSubscription<List<CustomerAIConversation>>? _conversationSubscription;
  StreamSubscription<List<CustomerAIMessage>>? _messageSubscription;

  int _productLoadRequestId = 0;

  static const List<String> suggestedQuestions = [
    'Tôi cần tìm một bộ chén cho gia đình 6 người.',
    'Gợi ý sản phẩm tốt trong khoảng giá 100.000đ đến 500.000đ.',
    'Có sản phẩm nào đang bán chạy và được nhiều khách yêu thích không?',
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

      customerId.value = user.uid;

      // ProductCardCompact sử dụng ProductController.instance.
      // Không tự tạo controller mới nếu controller chưa được đăng ký.
      if (!Get.isRegistered<ProductController>()) {
        throw StateError(
          'ProductController chưa được khởi tạo. '
          'Vui lòng quay lại trang chủ rồi mở Trợ lý AI.',
        );
      }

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
        .watchConversations(customerId: customerId.value)
        .listen(
          conversations.assignAll,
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

            _loadProductsForMessages(items);
            _scrollToLatestMessage();
          },
          onError: (error) {
            if (currentConversationId.value != conversationId) return;

            isLoadingMessages.value = false;
            errorMessage.value = _readableError(error);
          },
        );
  }

  Future<void> _loadProductsForMessages(List<CustomerAIMessage> items) async {
    final requestId = ++_productLoadRequestId;

    final ids = items
        .where((message) => !message.isUser)
        .expand((message) => message.productIds)
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .toList();

    if (ids.isEmpty) {
      productsById.clear();
      return;
    }

    try {
      final products = await productRepository.getFavouriteProducts(ids);

      // Bỏ qua kết quả cũ nếu đã có yêu cầu tải sản phẩm mới hơn.
      if (requestId != _productLoadRequestId) return;

      productsById.assignAll({for (final product in products) product.id: product});
    } catch (error) {
      if (requestId != _productLoadRequestId) return;
      errorMessage.value = _readableError(error);
    }
  }

  void openConversation(String conversationId) {
    final id = conversationId.trim();
    if (id.isEmpty) return;

    _productLoadRequestId++;

    currentConversationId.value = id;
    messages.clear();
    productsById.clear();
    errorMessage.value = '';

    _watchMessages(id);
  }

  void startNewConversation() {
    _messageSubscription?.cancel();
    _messageSubscription = null;

    _productLoadRequestId++;

    currentConversationId.value = null;
    messages.clear();
    productsById.clear();
    errorMessage.value = '';
    textController.clear();
    isLoadingMessages.value = false;
  }

  Future<void> sendMessage([String? value]) async {
    final question = (value ?? textController.text).trim();

    if (question.isEmpty || isSending.value) return;

    if (question.length > 2000) {
      errorMessage.value = 'Câu hỏi không được vượt quá 2.000 ký tự.';
      return;
    }

    if (customerId.value.isEmpty) {
      errorMessage.value = 'Chưa xác định được tài khoản Customer.';
      return;
    }

    final previousConversationId = currentConversationId.value;

    try {
      isSending.value = true;
      errorMessage.value = '';
      textController.clear();

      final clientMessageId = DateTime.now().microsecondsSinceEpoch.toString();

      final result = await _repository.sendMessage(
        message: question,
        conversationId: previousConversationId,
        clientMessageId: clientMessageId,
      );

      final returnedId = (result['conversationId'] ?? '').toString();

      if (returnedId.isEmpty) {
        throw StateError('Server không trả về conversationId.');
      }

      if (currentConversationId.value != returnedId) {
        currentConversationId.value = returnedId;
        messages.clear();
        productsById.clear();
        _watchMessages(returnedId);
      }

      _scrollToLatestMessage();
    } catch (error) {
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
      return 'Bạn không có quyền truy cập hội thoại này.';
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

    _productLoadRequestId++;

    textController.dispose();
    scrollController.dispose();

    super.onClose();
  }
}
