import '../../services/local_sig_api.dart';
import 'room_messages.dart';
import 'package:flutter/material.dart';
import '../../models/chat_room.dart';
import '../../services/chat_service.dart';
import 'widgets/chat_list_tile.dart';

class ChatPage extends StatelessWidget {
  final bool guest;
  final LocalSigApi? api;
  final List<RoomSummary> rooms;
  final VoidCallback? refresh;
  const ChatPage({
    super.key,
    this.guest = true,
    this.api,
    this.rooms = const [],
    this.refresh,
  });

  @override
  Widget build(BuildContext context) {
    if (!guest) {
      return ColoredBox(
        color: ChatColors.background,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(child: ChatTitleSection(roomCount: rooms.length)),
                IconButton(
                  tooltip: '채팅방 새로고침',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (rooms.isEmpty) const Center(child: Text('아직 열린 채팅방이 없어요.')),
            for (final room in rooms)
              Card(
                key: ValueKey(room.id),
                child: ListTile(
                  leading: ChatAvatar(name: room.label),
                  title: Text(room.label),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (room.at case final time?)
                        Text(
                          '${time.month}/${time.day} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (room.unread > 0) Badge.count(count: room.unread),
                    ],
                  ),
                  subtitle: Text(
                    room.last ?? '서로 확인한 매칭이에요.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () async {
                    final changed = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RoomMessages(
                          api: api!,
                          matchId: room.matchId,
                          roomId: room.id,
                          partner: room.label,
                        ),
                      ),
                    );
                    if (context.mounted && changed == true) refresh?.call();
                  },
                ),
              ),
          ],
        ),
      );
    }
    return Container(
      color: ChatColors.background,
      child: ValueListenableBuilder<List<ChatRoom>>(
        valueListenable: ChatService.instance.chatRoomsNotifier,
        builder: (context, rooms, child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 26, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChatTitleSection(roomCount: rooms.length),
                const SizedBox(height: 22),
                if (rooms.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: Text(
                        '게스트 모드에서는 채팅을 지원하지 않아요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: rooms.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      return ChatListTile(room: rooms[index]);
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class ChatColors {
  static const primary = Color(0xFFD45D65);
  static const background = Color(0xFFF8F9FE);
  static const textDark = Color(0xFF222B45);
  static const textGray = Color(0xFF9CA3AF);
  static const avatarGray = Color(0xFFD9D9D9);
}

class ChatTitleSection extends StatelessWidget {
  final int roomCount;

  const ChatTitleSection({super.key, required this.roomCount});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '채팅',
          style: TextStyle(
            color: ChatColors.textDark,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '채팅방 $roomCount개',
          style: const TextStyle(
            color: ChatColors.textGray,
            fontSize: 13,
            height: 1.35,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
