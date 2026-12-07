import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/chat/models/conversation_model.dart';
import 'package:shop_app/features/chat/screens/chat_conversation_screen.dart';
import 'package:shop_app/utils/constants/colors.dart';

class CustomerChatInboxScreen extends StatefulWidget {
  const CustomerChatInboxScreen({super.key});

  @override
  State<CustomerChatInboxScreen> createState() => _CustomerChatInboxScreenState();
}

class _CustomerChatInboxScreenState extends State<CustomerChatInboxScreen> {
  late final ChatController chatController;

  @override
  void initState() {
    super.initState();

    chatController = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put(ChatController());

    chatController.watchCustomerInbox();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: TColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0.5,
        title: const Text(
          'Tin nhắn',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: Obx(() {
        if (chatController.isLoadingCustomerInbox.value &&
            chatController.customerConversations.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (chatController.customerInboxError.value.isNotEmpty &&
            chatController.customerConversations.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 42, color: Colors.redAccent),
                  const SizedBox(height: 12),
                  Text(chatController.customerInboxError.value, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () {
                      chatController.watchCustomerInbox();
                    },
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        }

        final conversations = chatController.customerConversations.toList();

        if (conversations.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 14),
                const Text(
                  'Chưa có cuộc trò chuyện',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Các cuộc trò chuyện với cửa hàng sẽ xuất hiện ở đây.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            // Inbox đang được cập nhật bằng Firestore snapshots.
            // Không cần tải lại dữ liệu thủ công.
            await Future<void>.delayed(const Duration(milliseconds: 300));
          },
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: conversations.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, indent: 76, color: Colors.grey.shade200),
            itemBuilder: (context, index) {
              return _buildConversationItem(conversations[index]);
            },
          ),
        );
      }),
    );
  }

  Widget _buildConversationItem(ConversationModel conversation) {
    return Dismissible(
      key: ValueKey('customer_${conversation.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        color: const Color(0xFFDC2626),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Ẩn cuộc trò chuyện?'),
            content: const Text(
              'Cuộc trò chuyện sẽ bị ẩn khỏi Inbox của bạn. '
              'Lịch sử tin nhắn của người còn lại vẫn được giữ.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Ẩn', style: TextStyle(color: Color(0xFFDC2626))),
              ),
            ],
          ),
        );

        if (confirmed != true) return false;

        return chatController.hideConversation(conversation);
      },
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('Shops').doc(conversation.shopId).snapshots(),
        builder: (context, snapshot) {
          final shopData = snapshot.data?.data() ?? {};

          final shopName = (shopData['name'] ?? shopData['shopName'] ?? 'Cửa hàng').toString();

          final shopImage = (shopData['logo'] ?? shopData['logoUrl'] ?? '').toString();

          final unreadCount = conversation.customerUnreadCount;

          return Material(
            color: Colors.white,
            child: InkWell(
              onTap: () {
                Get.to(
                  () => ChatConversationScreen(conversationId: conversation.id, isSeller: false),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: Colors.grey.shade100,
                      backgroundImage: shopImage.isNotEmpty ? NetworkImage(shopImage) : null,
                      child: shopImage.isEmpty
                          ? const Icon(Icons.storefront_outlined, color: Colors.grey)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  shopName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: unreadCount > 0 ? FontWeight.w700 : FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _formatTime(conversation.lastMessageAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: unreadCount > 0
                                      ? const Color(0xFF16A34A)
                                      : Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _lastMessagePreview(conversation),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: unreadCount > 0 ? Colors.black87 : Colors.grey.shade600,
                                    fontWeight: unreadCount > 0
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                              if (unreadCount > 0) ...[
                                const SizedBox(width: 8),
                                Container(
                                  constraints: const BoxConstraints(minWidth: 19, minHeight: 19),
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFDC2626),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    unreadCount > 99 ? '99+' : unreadCount.toString(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _lastMessagePreview(ConversationModel conversation) {
    final content = conversation.lastMessage.trim();

    if (content.isEmpty) {
      return 'Bắt đầu trò chuyện';
    }

    if (conversation.lastMessageType.toUpperCase() == 'IMAGE') {
      return 'Đã gửi hình ảnh';
    }

    switch (conversation.lastSenderType.toUpperCase()) {
      case 'CUSTOMER':
        return 'Bạn: $content';
      case 'SELLER':
        return content;
      case 'AI':
        return 'Trợ lý AI: $content';
      default:
        return content;
    }
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return '';

    final now = DateTime.now();
    final date = dateTime.toLocal();

    final isSameDay = now.year == date.year && now.month == date.month && now.day == date.day;

    if (isSameDay) {
      return '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }

    final yesterday = now.subtract(const Duration(days: 1));

    final isYesterday =
        yesterday.year == date.year && yesterday.month == date.month && yesterday.day == date.day;

    if (isYesterday) return 'Hôm qua';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}
