import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/chat/models/conversation_model.dart';
import 'package:shop_app/features/chat/models/message_model.dart';
import 'package:shop_app/features/chat/widgets/chat_product_card.dart';
import 'package:shop_app/features/customer/models/product_model.dart';

class ChatConversationScreen extends StatefulWidget {
  const ChatConversationScreen({super.key, required this.conversationId, required this.isSeller});

  final String conversationId;
  final bool isSeller;

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final ChatController chatController;

  final Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>> _productFutures = {};

  Future<DocumentSnapshot<Map<String, dynamic>>> _getProductFuture(String productId) {
    return _productFutures.putIfAbsent(
      productId,
      () => FirebaseFirestore.instance.collection('Products').doc(productId).get(),
    );
  }

  @override
  void initState() {
    super.initState();

    chatController = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put(ChatController());

    if (chatController.currentConversationId != widget.conversationId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          chatController.bindConversation(widget.conversationId);
        }
      });
    }

    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 100) {
      chatController.loadMoreMessages();
    }
  }

  Future<void> _sendMessage() async {
    final content = _messageController.text.trim();

    if (content.isEmpty) return;

    final result = await chatController.sendTextMessage(content: content);

    if (result != null) {
      _messageController.clear();
    }
  }

  @override
  void dispose() {
    // Chỉ hủy binding nếu controller vẫn đang giữ
    // đúng conversation mà màn hình này phụ trách.
    unawaited(
      chatController.clearCurrentConversation(expectedConversationId: widget.conversationId),
    );

    _messageController.dispose();

    _scrollController
      ..removeListener(_onScroll)
      ..dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        foregroundColor: Colors.black87,
        titleSpacing: 0,
        title: Obx(() {
          final conversation = chatController.currentConversation.value;

          if (conversation == null) {
            return const Text(
              'Tin nhắn',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            );
          }

          final documentId = widget.isSeller ? conversation.customerId : conversation.shopId;

          final collection = widget.isSeller ? 'Users' : 'Shops';

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection(collection).doc(documentId).snapshots(),
            builder: (context, snapshot) {
              final data = snapshot.data?.data() ?? {};

              final name = widget.isSeller ? _customerName(data) : _shopName(data);

              final image = widget.isSeller ? _customerAvatar(data) : _shopAvatar(data);

              return Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
                    child: image.isEmpty
                        ? Icon(
                            widget.isSeller ? Icons.person_outline : Icons.storefront_outlined,
                            color: Colors.grey,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        _buildOtherUserActivity(conversation),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        }),
      ),
      body: Column(
        children: [
          _buildProductContext(),
          _buildAIStatus(),
          Expanded(
            child: Obx(() {
              if (chatController.isLoadingMessages.value && chatController.messages.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (chatController.messageError.value.isNotEmpty && chatController.messages.isEmpty) {
                return Center(child: Text(chatController.messageError.value));
              }

              if (chatController.messages.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text('Chưa có tin nhắn', style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 4),
                      Text(
                        'Hãy gửi lời nhắn đầu tiên.',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                      ),
                    ],
                  ),
                );
              }

              final messages = chatController.messages;

              return ListView.builder(
                controller: _scrollController,
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                itemCount: messages.length + (chatController.isLoadingMoreMessages.value ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == messages.length) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final message = messages[messages.length - 1 - index];

                  return _buildMessageBubble(message);
                },
              );
            }),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildProductContext() {
    return Obx(() {
      final conversation = chatController.currentConversation.value;

      // Conversation cũ vẫn dùng initialProductId nếu chưa có activeProductId.
      final productId = conversation == null
          ? ''
          : (conversation.activeProductId.isNotEmpty
                ? conversation.activeProductId
                : conversation.initialProductId);
      if (productId.trim().isEmpty) {
        return const SizedBox.shrink();
      }

      return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        key: ValueKey(productId),
        future: _getProductFuture(productId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const SizedBox.shrink();
          }

          final product = ProductModel.fromSnapshot(snapshot.data!);

          if (product.id.isEmpty) {
            return const SizedBox.shrink();
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ChatProductCard(
              product: product,
              header: 'Sản phẩm đang được trao đổi',
              showPurchaseActions: !widget.isSeller,
            ),
          );
        },
      );
    });
  }

  Widget _buildAIStatus() {
    return Obx(() {
      final status = chatController.aiStatus;
      final isUpdating = chatController.isUpdatingAI.value;
      final actionError = chatController.aiActionError.value;

      String text;
      Color color;
      IconData icon;

      switch (status) {
        case 'AI_ACTIVE':
          text = 'Trợ lý AI đang hỗ trợ';
          color = const Color(0xFF16A34A);
          icon = Icons.auto_awesome;
          break;

        case 'SELLER_HANDLING':
          text = 'Người bán đang tư vấn';
          color = const Color(0xFF2563EB);
          icon = Icons.person_outline;
          break;

        case 'AI_PAUSED':
          text = 'Trợ lý AI đang tạm dừng';
          color = Colors.grey;
          icon = Icons.pause_circle_outline;
          break;

        default:
          return const SizedBox.shrink();
      }

      Widget? actionButton;

      // CUSTOMER: Yêu cầu người bán tiếp quản.
      if (!widget.isSeller && status != 'SELLER_HANDLING') {
        actionButton = OutlinedButton.icon(
          onPressed: isUpdating
              ? null
              : () async {
                  await chatController.requestSellerSupport();
                },
          icon: isUpdating
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.support_agent, size: 17),
          label: const Text('Yêu cầu người bán hỗ trợ'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF2563EB),
            side: const BorderSide(color: Color(0xFFBFDBFE)),
            textStyle: const TextStyle(fontSize: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        );
      }

      // SELLER: Điều khiển trạng thái AI.
      if (widget.isSeller) {
        if (status == 'SELLER_HANDLING') {
          actionButton = OutlinedButton.icon(
            onPressed: isUpdating
                ? null
                : () async {
                    await chatController.finishSellerHandling();
                  },
            icon: isUpdating
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, size: 17),
            label: const Text('Kết thúc tư vấn, bật lại AI'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF16A34A),
              side: const BorderSide(color: Color(0xFFBBF7D0)),
              textStyle: const TextStyle(fontSize: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          );
        } else if (status == 'AI_ACTIVE') {
          actionButton = OutlinedButton.icon(
            onPressed: isUpdating
                ? null
                : () async {
                    await chatController.pauseAI();
                  },
            icon: isUpdating
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.pause, size: 17),
            label: const Text('Tạm dừng AI'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.grey.shade700,
              side: BorderSide(color: Colors.grey.shade300),
              textStyle: const TextStyle(fontSize: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          );
        } else if (status == 'AI_PAUSED') {
          actionButton = OutlinedButton.icon(
            onPressed: isUpdating
                ? null
                : () async {
                    await chatController.resumeAI();
                  },
            icon: isUpdating
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow, size: 17),
            label: const Text('Bật lại AI'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF16A34A),
              side: const BorderSide(color: Color(0xFFBBF7D0)),
              textStyle: const TextStyle(fontSize: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          );
        }
      }

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600),
                  ),
                ),
                if (isUpdating)
                  const SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),

            if (actionError.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(actionError, style: const TextStyle(fontSize: 11, color: Colors.red)),
            ],

            if (actionButton != null) ...[
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: actionButton),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildMessageBubble(MessageModel message) {
    final senderType = message.senderType.toUpperCase();

    final isMine = widget.isSeller ? senderType == 'SELLER' : senderType == 'CUSTOMER';

    final isAI = senderType == 'AI';
    final isSystem = senderType == 'SYSTEM';

    if (isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Text(
            message.content,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final bubbleColor = isAI
        ? Colors.white
        : isMine
        ? const Color(0xFFDCF8E8)
        : Colors.white;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: isMine ? () => _showMessageActions(message) : null,
        child: Column(
          crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isMine ? 14 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 14),
                ),
                border: isAI ? Border.all(color: const Color(0xFFBBF7D0)) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isAI)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome, size: 13, color: Color(0xFF16A34A)),
                          SizedBox(width: 4),
                          Text(
                            'Trợ lý AI',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF16A34A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    message.content,
                    style: const TextStyle(fontSize: 14, color: Color(0xFF252525), height: 1.4),
                  ),
                ],
              ),
            ),

            if (senderType == 'AI' || senderType == 'SELLER')
              _buildMessageSuggestedProducts(message),

            if (isMine)
              Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 5),
                child: _buildMessageReceipt(message),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Nhập tin nhắn...',
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
            const SizedBox(width: 8),
            Obx(() {
              return Material(
                color: const Color(0xFF16A34A),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: chatController.isSendingMessage.value ? null : _sendMessage,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: chatController.isSendingMessage.value
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  String _shopName(Map<String, dynamic> data) {
    return (data['name'] ?? data['shopName'] ?? 'Cửa hàng').toString();
  }

  String _shopAvatar(Map<String, dynamic> data) {
    return (data['logo'] ?? data['logoUrl'] ?? '').toString();
  }

  String _customerName(Map<String, dynamic> data) {
    final firstName = (data['FirstName'] ?? data['firstName'] ?? '').toString().trim();

    final lastName = (data['LastName'] ?? data['lastName'] ?? '').toString().trim();

    final fullName = '$firstName $lastName'.trim();

    if (fullName.isNotEmpty) return fullName;

    return (data['Username'] ?? data['username'] ?? data['name'] ?? 'Khách hàng').toString();
  }

  String _customerAvatar(Map<String, dynamic> data) {
    return (data['ProfilePicture'] ?? data['profilePicture'] ?? data['avatar'] ?? '')
        .toString()
        .trim();
  }

  Widget _buildMessageReceipt(MessageModel message) {
    final status = message.deliveryStatus.toUpperCase();

    String label;
    Color color;
    IconData icon;

    switch (status) {
      case 'READ':
        label = 'Đã xem';
        color = const Color(0xFF16A34A);
        icon = Icons.done_all;
        break;

      case 'DELIVERED':
        label = 'Đã nhận';
        color = Colors.grey.shade600;
        icon = Icons.done_all;
        break;

      default:
        label = 'Đã gửi';
        color = Colors.grey.shade500;
        icon = Icons.done;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: color)),
        const SizedBox(width: 3),
        Icon(icon, size: 13, color: color),
      ],
    );
  }

  Widget _activityRow(Map<String, dynamic> data) {
    final value = data['lastActiveAt'];

    if (value is! Timestamp) {
      return _buildStatusRow(text: 'Chưa cập nhật trạng thái', isActive: false);
    }

    final lastActive = value.toDate();
    final difference = DateTime.now().difference(lastActive);

    // Tránh trường hợp timestamp nằm trong tương lai hoặc dưới 5 phút.
    if (difference.isNegative || difference.inMinutes < 5) {
      return _buildStatusRow(text: 'Đang hoạt động', isActive: true);
    }

    if (difference.inMinutes < 60) {
      return _buildStatusRow(text: 'Hoạt động ${difference.inMinutes} phút trước', isActive: false);
    }

    if (difference.inHours < 24) {
      return _buildStatusRow(text: 'Hoạt động ${difference.inHours} giờ trước', isActive: false);
    }

    return _buildStatusRow(text: 'Hoạt động gần đây', isActive: false);
  }

  Widget _buildStatusRow({required String text, required bool isActive}) {
    final dotColor = isActive ? Colors.green : Colors.grey;
    final textColor = isActive ? Colors.green.shade700 : Colors.grey.shade600;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: textColor),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityStream(String userId) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('Users').doc(userId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Text(
            'Đang cập nhật trạng thái...',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          );
        }

        final userData = snapshot.data?.data() ?? {};

        return _activityRow(userData);
      },
    );
  }

  Widget _buildOtherUserActivity(ConversationModel conversation) {
    // Seller đang chat với Customer.
    // Customer ID đã có sẵn trong Conversation.
    if (widget.isSeller) {
      return _buildActivityStream(conversation.customerId);
    }

    // Customer đang chat với Seller.
    // Phải lấy ownerId từ Shop trước.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('Shops').doc(conversation.shopId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Text(
            'Đang cập nhật trạng thái...',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          );
        }

        final shopData = snapshot.data?.data();
        final ownerId = shopData?['ownerId']?.toString();

        if (ownerId == null || ownerId.isEmpty) {
          return Text(
            'Chưa cập nhật trạng thái',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          );
        }

        return _buildActivityStream(ownerId);
      },
    );
  }

  Future<void> _showMessageActions(MessageModel message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thu hồi tin nhắn?'),
        content: const Text('Tin nhắn sẽ được thay bằng thông báo đã thu hồi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Thu hồi', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final success = await chatController.deleteMessage(message);

    if (!mounted) return;

    if (!success) {
      Get.snackbar(
        'Không thể thu hồi',
        chatController.messageError.value,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Widget _buildMessageSuggestedProducts(MessageModel message) {
    final ids = <String>{
      if (message.productId != null && message.productId!.trim().isNotEmpty)
        message.productId!.trim(),
      ...message.suggestedProductIds.map((id) => id.trim()).where((id) => id.isNotEmpty),
    }.take(3).toList();

    if (ids.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sản phẩm được đề cập',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF374151)),
          ),
          const SizedBox(height: 8),

          ...ids.map(
            (productId) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: _getProductFuture(productId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox(
                      height: 75,
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    );
                  }

                  if (!snapshot.hasData ||
                      !snapshot.data!.exists ||
                      snapshot.data!.data() == null) {
                    return const SizedBox.shrink();
                  }

                  final product = ProductModel.fromSnapshot(snapshot.data!);

                  return ChatProductCard(product: product, showPurchaseActions: !widget.isSeller);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
