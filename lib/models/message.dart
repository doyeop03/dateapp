class Message {
  final String id, roomId, content;
  final DateTime timestamp;
  final bool isMe, readByOther;
  const Message({
    required this.id,
    required this.roomId,
    required this.content,
    required this.timestamp,
    required this.isMe,
    required this.readByOther,
  });
  String get formattedTime {
    final time = timestamp.toLocal();
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
