import 'chat_room.dart';
import 'match_item.dart';
import 'notification_item.dart';
import 'waiting_user.dart';

typedef HomeSummary = ({
  int registeredCount,
  int matchCount,
  int unreadNotificationCount,
  List<NotificationItem> recentNotifications,
});
typedef BlockItem = ({String id, String label, DateTime createdAt});
typedef Page<T> = ({List<T> items, String? nextCursor});
typedef StateHint = ({String eventId, String type, String? resourceId});

/// 계정별 조회 결과를 한 번에 교체해 탭 사이의 상태 불일치를 방지합니다.
class MatchSnapshot {
  final List<WaitingUser> waiting;
  final List<MatchItem> matches;
  final List<NotificationItem> notifications;
  final List<ChatRoom> rooms;
  final List<BlockItem> blocks;
  final HomeSummary summary;
  const MatchSnapshot({
    this.waiting = const [],
    this.matches = const [],
    this.notifications = const [],
    this.rooms = const [],
    this.blocks = const [],
    this.summary = (
      registeredCount: 0,
      matchCount: 0,
      unreadNotificationCount: 0,
      recentNotifications: const <NotificationItem>[],
    ),
  });
}
