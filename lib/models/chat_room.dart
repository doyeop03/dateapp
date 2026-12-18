import 'message.dart';

class ChatRoom {
  final String id;
  final String targetName;
  final String targetPhone;
  final String? targetProfileImage;
  final String lastMessage;
  final DateTime lastMessageTime;
  final int unreadCount;
  final List<Message> messages;

  ChatRoom({
    required this.id,
    required this.targetName,
    required this.targetPhone,
    this.targetProfileImage,
    required this.lastMessage,
    required this.lastMessageTime,
    this.unreadCount = 0,
    required this.messages,
  });

  ChatRoom copyWith({
    String? id,
    String? targetName,
    String? targetPhone,
    String? targetProfileImage,
    String? lastMessage,
    DateTime? lastMessageTime,
    int? unreadCount,
    List<Message>? messages,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      targetName: targetName ?? this.targetName,
      targetPhone: targetPhone ?? this.targetPhone,
      targetProfileImage: targetProfileImage ?? this.targetProfileImage,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      unreadCount: unreadCount ?? this.unreadCount,
      messages: messages ?? this.messages,
    );
  }

  String get formattedTime {
    final now = DateTime.now();
    final diff = now.difference(lastMessageTime);

    if (diff.inMinutes < 1) {
      return '방금전';
    } else if (diff.inHours < 24 && now.day == lastMessageTime.day) {
      final hour = lastMessageTime.hour > 12 ? '오후 ${lastMessageTime.hour - 12}' : '오전 ${lastMessageTime.hour}';
      final minute = lastMessageTime.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } else if (diff.inDays < 2) {
      return '어제';
    } else {
      return '${lastMessageTime.month}/${lastMessageTime.day}';
    }
  }
}
