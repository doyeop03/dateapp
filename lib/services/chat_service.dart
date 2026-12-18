import 'package:flutter/foundation.dart';
import '../models/chat_room.dart';
import '../models/message.dart';

class ChatService {
  static final ChatService instance = ChatService._internal();
  ChatService._internal();

  /// 채팅방 목록 상태
  final ValueNotifier<List<ChatRoom>> chatRoomsNotifier =
      ValueNotifier<List<ChatRoom>>([]);

  /// 메시지 전송
  Future<void> sendMessage(String roomId, String content) async {
    if (content.trim().isEmpty) return;

    final currentRooms = List<ChatRoom>.from(chatRoomsNotifier.value);
    final roomIndex = currentRooms.indexWhere((r) => r.id == roomId);

    if (roomIndex == -1) return;

    final room = currentRooms[roomIndex];
    final myMessage = Message(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      roomId: roomId,
      senderName: '나',
      content: content.trim(),
      timestamp: DateTime.now(),
      isMe: true,
    );

    final updatedMessages = [...room.messages, myMessage];
    final updatedRoom = room.copyWith(
      lastMessage: content.trim(),
      lastMessageTime: DateTime.now(),
      messages: updatedMessages,
      unreadCount: 0,
    );

    currentRooms[roomIndex] = updatedRoom;
    chatRoomsNotifier.value = currentRooms;
  }
}
