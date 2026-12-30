import 'package:flutter/material.dart';
import '../../../models/chat_room.dart';
import '../chat_detail_screen.dart';
import '../chat_screen.dart';

class ChatListTile extends StatelessWidget {
  final ChatRoom room;

  const ChatListTile({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatDetailScreen(roomId: room.id),
            ),
          );
        },
        child: Ink(
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(6),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              ChatAvatar(name: room.targetName),
              const SizedBox(width: 13),
              Expanded(child: ChatTextArea(room: room)),
              const SizedBox(width: 10),
              ChatTrailingInfo(room: room),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatAvatar extends StatelessWidget {
  final String name;

  const ChatAvatar({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 21,
      backgroundColor: ChatColors.primary,
      child: Text(
        name.isNotEmpty ? name.characters.first : '유',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class ChatTextArea extends StatelessWidget {
  final ChatRoom room;

  const ChatTextArea({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          room.targetName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: ChatColors.textDark,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          room.lastMessage.isEmpty ? '첫 메시지를 보내 보세요.' : room.lastMessage,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: ChatColors.textGray,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class ChatTrailingInfo extends StatelessWidget {
  final ChatRoom room;

  const ChatTrailingInfo({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    final hasUnread = room.unreadCount > 0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          room.formattedTime,
          style: const TextStyle(
            color: ChatColors.textGray,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 7),
        if (hasUnread)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: const BoxDecoration(
              color: ChatColors.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${room.unreadCount}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        else
          const SizedBox(height: 20),
      ],
    );
  }
}
