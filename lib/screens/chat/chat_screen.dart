import 'package:flutter/material.dart';

import '../../services/match_controller.dart';
import 'widgets/chat_list_tile.dart';

class ChatPage extends StatelessWidget {
  const ChatPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ChatColors.background,
      child: ValueListenableBuilder(
        valueListenable: MatchController.instance.snapshot,
        builder: (context, snapshot, child) {
          final rooms = snapshot.rooms;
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
                    child: const Center(
                      child: Text(
                        '두 사람 모두 상대를 공개하면 채팅이 열려요.',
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
