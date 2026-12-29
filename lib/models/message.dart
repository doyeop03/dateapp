class Message {
  final String id;
  final String roomId;
  final String senderName;
  final String content;
  final DateTime timestamp;
  final bool isMe;
  final bool readByOther;

  Message({
    required this.id,
    required this.roomId,
    required this.senderName,
    required this.content,
    required this.timestamp,
    required this.isMe,
    this.readByOther = false,
  });

  String get formattedTime {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
