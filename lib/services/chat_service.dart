import '../models/chat_room.dart';
import '../models/match_snapshot.dart';
import '../models/message.dart';

/// 채팅방의 참여 권한과 읽음 위치는 서버가 관리합니다.
abstract interface class ChatService {
  Future<Page<ChatRoom>> listMyChatRooms({int limit = 20, String? cursor});
  Future<Page<Message>> listMessages(
    String roomId, {
    int limit = 20,
    String? cursor,
  });
  Future<void> leaveChatRoom(String roomId, {required String requestId});
  Future<Message> sendMessage(
    String roomId, {
    required String clientMessageId,
    required String content,
  });
  Future<int> markRoomRead(String roomId, {required String throughMessageId});
  Stream<StateHint> onRoomStateChanged(String roomId);
}
