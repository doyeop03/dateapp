enum NoticeType { matchCreated, chatReady, newMessage }

class NotificationItem {
  final String id, title, body;
  final String? matchId, roomId;
  final DateTime createdAt;
  final NoticeType type;
  final bool isRead;
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.matchId,
    this.roomId,
    required this.createdAt,
    required this.isRead,
  });
}
