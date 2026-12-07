import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import 'package:shop_app/features/customer/controllers/ai/customer_ai_controller.dart';
import 'package:shop_app/features/customer/models/ai/customer_ai_conversation_model.dart';
import 'package:shop_app/features/customer/models/ai/customer_ai_message_model.dart';
import 'package:shop_app/features/customer/models/product_model.dart';
import 'package:shop_app/features/customer/screens/ai_shopping/widgets/customer_ai_product_list.dart';
import 'package:shop_app/utils/constants/colors.dart';

class CustomerAiShoppingScreen extends StatefulWidget {
  const CustomerAiShoppingScreen({super.key});

  @override
  State<CustomerAiShoppingScreen> createState() => _CustomerAiShoppingScreenState();
}

class _CustomerAiShoppingScreenState extends State<CustomerAiShoppingScreen> {
  late final CustomerAIController controller;

  static const Color primary = Color(0xFF16A34A);
  static const Color background = Color(0xFFF7F8FA);

  @override
  void initState() {
    super.initState();
    controller = Get.put(CustomerAIController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<CustomerAIController>()) {
      Get.delete<CustomerAIController>();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: TColors.primary,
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
              'Trợ lý mua sắm AI',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              'Tư vấn và tìm sản phẩm phù hợp',
              style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Cuộc trò chuyện mới',
            onPressed: controller.startNewConversation,
            icon: const Icon(Iconsax.message_add_copy, color: Colors.white),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu, color: Colors.white),
            onSelected: (value) {
              if (value == 'history') _showHistory();
              if (value == 'new') controller.startNewConversation();
            },
            itemBuilder: (_) => const [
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

        if (controller.errorMessage.value.isNotEmpty && controller.customerId.value.isEmpty) {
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
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
        itemCount: controller.messages.length,
        itemBuilder: (context, index) {
          final message = controller.messages[index];
          return _buildMessage(message);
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
              'Xin chào! Bạn đang tìm sản phẩm nào?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hãy mô tả nhu cầu, ngân sách hoặc mục đích sử dụng. '
            'Tôi sẽ tìm sản phẩm phù hợp từ các cửa hàng đang hoạt động.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.black54, height: 1.5),
          ),
          const SizedBox(height: 30),
          const Text(
            'Bạn có thể bắt đầu bằng câu hỏi:',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ...CustomerAIController.suggestedQuestions.map(_buildSuggestion),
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
      onTap: controller.isSending.value ? null : () => controller.sendMessage(question),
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

  Widget _buildMessage(CustomerAIMessage message) {
    final isUser = message.isUser;

    final products = message.productIds
        .map((id) => controller.productsById[id])
        .whereType<ProductModel>()
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.84),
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
                          style: TextStyle(
                            color: primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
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
          ),
          if (!isUser && products.isNotEmpty) ...[
            const SizedBox(height: 10),
            CustomerAIProductList(products: products),
          ],
        ],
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
                        hintText: 'Bạn đang muốn tìm sản phẩm gì?',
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
      builder: (sheetContext) {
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
                        onPressed: () => Navigator.pop(sheetContext),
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
                        return _buildHistoryItem(item, sheetContext);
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

  Widget _buildHistoryItem(CustomerAIConversation item, BuildContext sheetContext) {
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFE8F5E9),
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
        Navigator.pop(sheetContext);
        controller.openConversation(item.id);
      },
    );
  }
}
