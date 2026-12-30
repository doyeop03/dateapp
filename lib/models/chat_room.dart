import 'package:flutter/material.dart' show DateUtils;

enum RoomState { active, closed }

class ChatRoom {
  final String id, matchId, targetName, lastMessage;
  final DateTime? lastMessageTime;
  final int unreadCount;
  final RoomState state;
  const ChatRoom({
    required this.id,
    required this.matchId,
    required this.targetName,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.unreadCount,
    this.state = RoomState.active,
  });
  String get formattedTime {
    final time = lastMessageTime?.toLocal();
    if (time == null) return '';
    final now = DateTime.now();
    if (!DateUtils.isSameDay(time, now)) return '${time.month}/${time.day}';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
