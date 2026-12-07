import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:shop_app/data/orders/order_repository.dart';
import 'package:shop_app/features/chat/screens/chat_conversation_screen.dart';
import 'package:shop_app/features/customer/screens/order/order.dart';
import 'package:shop_app/features/customer/screens/order/order_detail.dart';
import 'package:shop_app/features/customer/screens/product_reviews/product_reviews_rating.dart';
import 'package:shop_app/features/seller/screens/dashboard/seller_dashboard_screen.dart';
import 'package:shop_app/features/seller/screens/notifications/seller_notification_screen.dart';
import 'package:shop_app/features/seller/screens/shop_follow/seller_follower_detail_screen.dart';
import 'package:shop_app/navigation_menu.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('[FCM Background] ${message.notification?.title}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localPlugin = FlutterLocalNotificationsPlugin();

  static const _orderChannel = AndroidNotificationChannel(
    'order_channel',
    'Đơn hàng',
    description: 'Thông báo trạng thái đơn hàng',
    importance: Importance.high,
    playSound: true,
  );
  static const _promoChannel = AndroidNotificationChannel(
    'promo_channel',
    'Khuyến mãi',
    importance: Importance.defaultImportance,
  );
  static const _chatChannel = AndroidNotificationChannel(
    'chat_channel',
    'Tin nhắn',
    importance: Importance.high,
    playSound: true,
  );
  static const _generalChannel = AndroidNotificationChannel(
    'general_channel',
    'Thông báo chung',
    importance: Importance.defaultImportance,
  );

  Future<void> init() async {
    await _fcm.requestPermission(alert: true, badge: true, sound: true);

    await _localPlugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        _handlePayload(response.payload ?? '');
      },
    );

    final androidPlugin = _localPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_orderChannel);
    await androidPlugin?.createNotificationChannel(_promoChannel);
    await androidPlugin?.createNotificationChannel(_chatChannel);
    await androidPlugin?.createNotificationChannel(_generalChannel);

    _listenForeground();
    _listenBackground();
    await _handleTerminated();
  }

  void _listenForeground() {
    FirebaseMessaging.onMessage.listen((message) {
      _showLocalNotification(message);
    });
  }

  void _listenBackground() {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _navigateFromData(message.data);
    });
  }

  Future<void> _handleTerminated() async {
    final message = await _fcm.getInitialMessage();
    if (message != null) {
      await Future.delayed(const Duration(seconds: 2));
      _navigateFromData(message.data);
    }
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    final type = message.data['type'] ?? 'general';

    await _localPlugin.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _getChannelId(type),
          _getChannelName(type),
          importance: (type == 'order' || type == 'chat')
              ? Importance.high
              : Importance.defaultImportance,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  void _handlePayload(String payload) {
    if (payload.isEmpty) return;

    try {
      final decoded = jsonDecode(payload);

      if (decoded is Map) {
        _navigateFromData(Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      print('[NotificationService] Invalid notification payload: $e');

      // Payload cũ có dạng key=value|key=value.
      final data = <String, dynamic>{};

      for (final part in payload.split('|')) {
        final separatorIndex = part.indexOf('=');

        if (separatorIndex <= 0) continue;

        final key = part.substring(0, separatorIndex);
        final value = part.substring(separatorIndex + 1);

        data[key] = value;
      }

      if (data.isNotEmpty) {
        _navigateFromData(data);
      }
    }
  }

  /// Navigation trực tiếp — không dùng named routes
  Future<void> _navigateFromData(Map<String, dynamic> data) async {
    final type = (data['type'] ?? '').toString();
    final orderId = (data['orderId'] ?? '').toString().trim();

    final recipientRole = (data['recipientRole'] ?? '').toString().toUpperCase();

    if (recipientRole == 'SELLER') {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) return;

      final subtype = (data['subtype'] ?? '').toString();

      // Đưa ứng dụng về giao diện Seller.
      Get.offAll(() => const SellerDashboardScreen());

      await Future.delayed(const Duration(milliseconds: 300));

      if (subtype == 'new_follower') {
        final customerId = (data['customerId'] ?? '').toString().trim();

        if (customerId.isNotEmpty) {
          Get.to(() => SellerFollowerDetailScreen(customerId: customerId));
        }

        return;
      }

      // Đơn hàng và trạng thái duyệt sản phẩm:
      // mở màn hình danh sách thông báo, không mở chi tiết đơn/sản phẩm.
      Get.to(() => const SellerNotificationScreen());
      return;
    }

    switch (type) {
      case 'order':
      case 'review':
        final subtype = (data['subtype'] ?? '').toString();

        if (subtype == 'seller_reply') {
          final productId = (data['productId'] ?? '').toString().trim();
          final reviewId = (data['reviewId'] ?? '').toString().trim();

          if (productId.isNotEmpty && reviewId.isNotEmpty) {
            Get.to(() => ProductReviewsRating(productId: productId, reviewId: reviewId));
          } else {
            Get.offAll(() => NavigationMenu());
          }
          return;
        }

        Get.offAll(() => NavigationMenu());
        return;

      case 'chat':
        final conversationId = (data['conversationId'] ?? data['chatId'] ?? '').toString().trim();

        if (conversationId.isEmpty) {
          Get.offAll(() => NavigationMenu());
          return;
        }

        try {
          final uid = FirebaseAuth.instance.currentUser?.uid;

          if (uid == null) {
            Get.offAll(() => NavigationMenu());
            return;
          }

          final snapshot = await FirebaseFirestore.instance
              .collection('Conversations')
              .doc(conversationId)
              .get();

          if (!snapshot.exists) {
            Get.offAll(() => NavigationMenu());
            return;
          }

          final conversation = snapshot.data()!;
          final sellerId = (conversation['sellerId'] ?? '').toString();
          final customerId = (conversation['customerId'] ?? '').toString();

          final isSeller = uid == sellerId;

          if (!isSeller && uid != customerId) {
            Get.offAll(() => NavigationMenu());
            return;
          }

          Get.to(() => ChatConversationScreen(conversationId: conversationId, isSeller: isSeller));
        } catch (error) {
          debugPrint('[NotificationService] Cannot open chat: $error');
          Get.offAll(() => NavigationMenu());
        }
        break;
      case 'promo':
      case 'personal':
      default:
        Get.offAll(() => NavigationMenu());
        break;
    }
  }

  String _getChannelId(String type) {
    switch (type) {
      case 'order':
        return _orderChannel.id;
      case 'promo':
        return _promoChannel.id;
      case 'chat':
        return _chatChannel.id;
      default:
        return _generalChannel.id;
    }
  }

  String _getChannelName(String type) {
    switch (type) {
      case 'order':
        return _orderChannel.name;
      case 'promo':
        return _promoChannel.name;
      case 'chat':
        return _chatChannel.name;
      default:
        return _generalChannel.name;
    }
  }

  Future<String?> getToken() async => await _fcm.getToken();
}
