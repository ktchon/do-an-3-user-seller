import 'package:shop_app/data/notification/notification_repository.dart';
import 'package:shop_app/features/customer/models/notification/notification_model.dart';

class SellerNotificationRepository {
  final NotificationRepository _notificationRepository;

  SellerNotificationRepository({NotificationRepository? notificationRepository})
    : _notificationRepository = notificationRepository ?? NotificationRepository();

  Stream<List<AppNotification>> watchNotifications(String sellerId) {
    return _notificationRepository.watchUserNotifications(sellerId);
  }

  Stream<int> watchUnreadCount(String sellerId) {
    return _notificationRepository.watchUnreadCount(sellerId);
  }

  Future<void> markAsRead(String notificationId) {
    return _notificationRepository.markAsRead(notificationId);
  }

  Future<void> markAllAsRead(String sellerId) {
    return _notificationRepository.markAllAsRead(sellerId);
  }

  Future<void> deleteNotification(String notificationId) {
    return _notificationRepository.deleteNotification(notificationId);
  }
}
