import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/seller/controllers/seller_ai_controller.dart';
import 'package:shop_app/features/seller/models/seller_ai_conversation_model.dart';
import 'package:shop_app/features/seller/models/seller_ai_message_model.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerAiBusinessScreen extends StatefulWidget {
  const SellerAiBusinessScreen({super.key});

  @override
  State<SellerAiBusinessScreen> createState() => _SellerAiBusinessScreenState();
}

class _SellerAiBusinessScreenState extends State<SellerAiBusinessScreen> {
  late final SellerAIController controller;

  static const Color primary = Color(0xFF002991);
  static const Color background = Color(0xFFF7F8FA);

  @override
  void initState() {
    super.initState();

    controller = Get.put(SellerAIController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<SellerAIController>()) {
      Get.delete<SellerAIController>();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: TColors.primarySeller,
        foregroundColor: Colors.black87,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Iconsax.arrow_left_1_copy, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Trợ lý AI',
              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              'Phân tích kinh doanh cửa hàng',
              style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            onPressed: controller.startNewConversation,
            icon: const Icon(Iconsax.message_add, color: Colors.white),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Iconsax.more, color: Colors.white),
            onSelected: (value) {
              if (value == 'history') {
                _showHistory();
              } else if (value == 'new') {
                controller.startNewConversation();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'history',
                child: Row(
                  children: [
                    Icon(Iconsax.clock, size: 19),
                    SizedBox(width: 10),
                    Text('Lịch sử hội thoại'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'new',
                child: Row(
                  children: [
                    Icon(Iconsax.message_add, size: 19),
                    SizedBox(width: 10),
                    Text('Cuộc trò chuyện mới'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isInitializing.value) {
          return const Center(child: CircularProgressIndicator(color: primary));
        }

        if (controller.errorMessage.value.isNotEmpty && controller.shopId.value.isEmpty) {
          return _buildErrorState(controller.errorMessage.value);
        }

        return Column(
          children: [
            Expanded(child: _buildConversationBody()),
            _buildInputArea(),
          ],
        );
      }),
    );
  }

  Widget _buildConversationBody() {
    return Obx(() {
      if (controller.messages.isEmpty) {
        return _buildWelcome();
      }

      return ListView.builder(
        controller: controller.scrollController,
        reverse: false,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        itemCount: controller.messages.length,
        itemBuilder: (context, index) {
          // Dữ liệu đã được sắp xếp tăng dần theo thời gian.
          // Hiển thị trực tiếp: USER trước, ASSISTANT sau.
          final message = controller.messages[index];

          return _buildMessageBubble(message);
        },
      );
    });
  }

  Widget _buildWelcome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 36, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Image.asset(height: 72, width: 72, "assets/logo/ai_assistant.png")),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'Xin chào! Tôi có thể giúp gì cho bạn?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tôi có thể phân tích doanh thu, đơn hàng, '
            'sản phẩm bán chạy và tình trạng tồn kho '
            'để giúp bạn đưa ra quyết định kinh doanh.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
          ),
          const SizedBox(height: 30),
          const Text(
            'Bạn có thể bắt đầu bằng câu hỏi:',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ...SellerAIController.suggestedQuestions.map((question) => _buildSuggestion(question)),
          const SizedBox(height: 12),
          Obx(() {
            if (controller.errorMessage.value.isEmpty) {
              return const SizedBox.shrink();
            }

            return _buildInlineError(controller.errorMessage.value);
          }),
        ],
      ),
    );
  }

  Widget _buildSuggestion(String question) {
    return InkWell(
      onTap: () {
        controller.sendMessage(question);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            const Icon(Iconsax.message_question, size: 19, color: primary),
            const SizedBox(width: 12),
            Expanded(child: Text(question, style: const TextStyle(fontSize: 13, height: 1.4))),
            const Icon(Iconsax.arrow_up_1, size: 16, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(SellerAIMessage message) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser ? null : Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Iconsax.magic_star, color: primary, size: 15),
                  SizedBox(width: 6),
                  Text(
                    'Trợ lý AI',
                    style: TextStyle(color: primary, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            SelectableText(
              message.content,
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: isUser ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() {
              if (controller.errorMessage.value.isEmpty) {
                return const SizedBox.shrink();
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildInlineError(controller.errorMessage.value),
              );
            }),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: TextField(
                      controller: controller.textController,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => controller.sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Hỏi về tình hình kinh doanh...',
                        counterText: '',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 17, vertical: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Obx(() {
                  final sending = controller.isSending.value;

                  return SizedBox(
                    width: 46,
                    height: 46,
                    child: IconButton.filled(
                      onPressed: sending ? null : () => controller.sendMessage(),
                      style: IconButton.styleFrom(
                        backgroundColor: primary,
                        disabledBackgroundColor: primary.withValues(alpha: 0.5),
                      ),
                      icon: sending
                          ? const SizedBox(
                              width: 19,
                              height: 19,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Iconsax.send_1, color: Colors.white, size: 20),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineError(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: const TextStyle(color: Color(0xFFBE123C), fontSize: 12)),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.info_circle, size: 48, color: Colors.redAccent),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            ElevatedButton(onPressed: controller.initialize, child: const Text('Thử lại')),
          ],
        ),
      ),
    );
  }

  void _showHistory() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 10, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Lịch sử hội thoại',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Iconsax.close_circle),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: Obx(() {
                    if (controller.conversations.isEmpty) {
                      return const Center(
                        child: Text(
                          'Bạn chưa có cuộc trò chuyện nào.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: controller.conversations.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = controller.conversations[index];

                        return _buildHistoryItem(item);
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistoryItem(SellerAIConversation item) {
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFE8EEF9),
        child: Icon(Iconsax.message, color: primary, size: 19),
      ),
      title: Text(
        item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        item.lastMessage,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      onTap: () {
        Navigator.pop(context);
        controller.openConversation(item.id);
      },
    );
  }
}
