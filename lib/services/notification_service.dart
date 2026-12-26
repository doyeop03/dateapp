import '../models/match_snapshot.dart';
import '../models/notification_item.dart';

abstract interface class NotificationService {
  Future<Page<NotificationItem>> listMyNotifications({
    int limit = 20,
    String? cursor,
    bool unreadOnly = false,
  });
  Future<int> markNotificationsRead(List<String> notificationIds);
}
