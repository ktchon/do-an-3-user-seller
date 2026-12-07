import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:shop_app/features/chat/controllers/chat_controller.dart';
import 'package:shop_app/features/customer/screens/chat/customer_chat_inbox_screen.dart';

class ChatInboxIconButton extends StatefulWidget {
  const ChatInboxIconButton({
    super.key,
    this.iconSize = 22,
    this.color = Colors.white,
    this.autoWatchInbox = true,
    this.badgeRight = 10,
    this.badgeTop = 9,
  });

  final double iconSize;
  final Color color;
  final bool autoWatchInbox;
  final double badgeRight;
  final double badgeTop;

  @override
  State<ChatInboxIconButton> createState() => _ChatInboxIconButtonState();
}

class _ChatInboxIconButtonState extends State<ChatInboxIconButton> {
  late final ChatController chatController;

  @override
  void initState() {
    super.initState();

    chatController = Get.isRegistered<ChatController>()
        ? Get.find<ChatController>()
        : Get.put(ChatController());

    if (widget.autoWatchInbox) {
      unawaited(chatController.watchCustomerInbox());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final unreadCount = chatController.totalCustomerUnreadCount;

      return Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            onPressed: () {
              Get.to(() => const CustomerChatInboxScreen());
            },
            icon: Icon(CupertinoIcons.chat_bubble_2, size: widget.iconSize, color: widget.color),
          ),
          if (unreadCount > 0)
            Positioned(
              right: widget.badgeRight,
              top: widget.badgeTop,
              child: IgnorePointer(
                child: Container(
                  height: 8,
                  width: 8,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
