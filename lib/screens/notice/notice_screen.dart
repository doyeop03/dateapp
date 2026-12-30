import 'package:flutter/material.dart';

import '../../models/notification_item.dart';
import '../../services/match_controller.dart';
import '../friend/match_feedback.dart';
import '../chat/chat_detail_screen.dart';

class NoticePage extends StatelessWidget {
  const NoticePage({super.key, required this.onOpenMatch});

  final VoidCallback onOpenMatch;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      // 상단 앱바: 뒤로가기 버튼과 '알림' 타이틀
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FE),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.grey, size: 20),
          onPressed: () => Navigator.pop(context), // 이전 화면으로 돌아가기
        ),
        titleSpacing: 0,
        title: const Text(
          '알림',
          style: TextStyle(
            color: Color(0xFF2D3E50),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: ValueListenableBuilder(
        valueListenable: MatchController.instance.snapshot,
        builder: (context, data, _) {
          if (data.notifications.isEmpty) {
            return const Center(child: Text('새 알림이 없어요.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: data.notifications.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = data.notifications[index];
              return Material(
                color: item.isRead ? Colors.white : const Color(0xFFFFF3F4),
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  leading: Icon(
                    item.isRead ? Icons.favorite_border : Icons.favorite,
                  ),
                  title: Text(item.title),
                  subtitle: Text(
                    '${item.body}\n${MaterialLocalizations.of(context).formatShortDate(item.createdAt.toLocal())}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      openNotice(context, item, onOpenMatch, closePage: true),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> openNotice(
  BuildContext context,
  NotificationItem item,
  VoidCallback onOpenMatch, {
  bool closePage = false,
}) async {
  try {
    if (!item.isRead) {
      await MatchController.instance.readNotification(item.id);
    }
    if (!context.mounted) return;
    final roomId = item.roomId;
    if (roomId != null) {
      if (!MatchController.instance.snapshot.value.rooms.any(
        (r) => r.id == roomId,
      )) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('이 채팅방은 이용할 수 없어요.')));
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatDetailScreen(roomId: roomId)),
      );
      return;
    }
    if (closePage) Navigator.pop(context);
    onOpenMatch();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(matchErrorMessage(error))));
    }
  }
}
