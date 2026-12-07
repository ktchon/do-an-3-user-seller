import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/chat/models/conversation_model.dart';
import 'package:shop_app/features/chat/screens/chat_conversation_screen.dart';
import 'package:shop_app/features/seller/widgets/seller_scaffold.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerChatInboxScreen extends StatefulWidget {
  const SellerChatInboxScreen({super.key});

  @override
  State<SellerChatInboxScreen> createState() => _SellerChatInboxScreenState();
}

class _SellerChatInboxScreenState extends State<SellerChatInboxScreen> {
  late final ChatController controller;

  @override
  void initState() {
    super.initState();

    controller = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put(ChatController());

    controller.watchSellerInbox();
  }

  Future<void> _openConversation(ConversationModel conversation) async {
    await controller.bindConversation(conversation.id);

    if (!mounted) return;

    if (controller.currentConversationId == conversation.id) {
      Get.to(() => ChatConversationScreen(conversationId: conversation.id, isSeller: true));
    } else {
      Get.snackbar(
        'Không thể mở tin nhắn',
        controller.conversationError.value.isNotEmpty
            ? controller.conversationError.value
            : 'Vui lòng thử lại.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SellerScaffold(
      title: 'Tin nhắn',
      backgroundColor: const Color(0xFFF7F8FA),
      appBarBackgroundColor: TColors.primarySeller,
      appBarForegroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Làm mới',
          onPressed: controller.watchSellerInbox,
          icon: const Icon(Icons.refresh, color: Colors.white),
        ),
      ],
      body: Obx(() {
        if (controller.isLoadingSellerInbox.value && controller.sellerConversations.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.sellerInboxError.value.isNotEmpty &&
            controller.sellerConversations.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 42, color: Colors.redAccent),
                  const SizedBox(height: 12),
                  const Text('Không thể tải danh sách tin nhắn.'),
                  const SizedBox(height: 8),
                  Text(
                    controller.sellerInboxError.value,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  TextButton(onPressed: controller.watchSellerInbox, child: const Text('Thử lại')),
                ],
              ),
            ),
          );
        }

        if (controller.sellerConversations.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline, size: 58, color: Colors.grey.shade400),
                const SizedBox(height: 14),
                const Text(
                  'Chưa có cuộc trò chuyện',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tin nhắn từ khách hàng sẽ xuất hiện tại đây.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: controller.sellerConversations.length,
          separatorBuilder: (_, __) => Divider(height: 1, indent: 76, color: Colors.grey.shade200),
          itemBuilder: (context, index) {
            final conversation = controller.sellerConversations[index];

            return Dismissible(
              key: ValueKey('seller_${conversation.id}'),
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
                      'Cuộc trò chuyện chỉ bị ẩn khỏi Inbox của cửa hàng. '
                      'Customer vẫn giữ được lịch sử tin nhắn.',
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

                return controller.hideConversation(conversation);
              },
              child: _SellerConversationTile(
                conversation: conversation,
                onTap: () => _openConversation(conversation),
              ),
            );
          },
        );
      }),
    );
  }
}

class _SellerConversationTile extends StatelessWidget {
  const _SellerConversationTile({required this.conversation, required this.onTap});

  final ConversationModel conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Users')
          .doc(conversation.customerId)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};

        final firstName = (data['FirstName'] ?? data['firstName'] ?? '').toString();

        final lastName = (data['LastName'] ?? data['lastName'] ?? '').toString();

        final fullName = '$firstName $lastName'.trim();

        final name = fullName.isNotEmpty
            ? fullName
            : (data['Username'] ?? data['username'] ?? data['name'] ?? 'Khách hàng').toString();

        final avatar = (data['ProfilePicture'] ?? data['profilePicture'] ?? data['avatar'] ?? '')
            .toString()
            .trim();
        final unread = conversation.sellerUnreadCount;

        return ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          leading: CircleAvatar(
            radius: 26,
            backgroundColor: Colors.grey.shade200,
            backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
            child: avatar.isEmpty ? const Icon(Icons.person_outline, color: Colors.grey) : null,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (unread > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: const BoxDecoration(
                    color: TColors.primarySeller,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              conversation.lastMessage.isNotEmpty
                  ? conversation.lastMessage
                  : 'Bắt đầu cuộc trò chuyện',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: unread > 0 ? Colors.black87 : Colors.grey.shade600,
                fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
        );
      },
    );
  }
}
