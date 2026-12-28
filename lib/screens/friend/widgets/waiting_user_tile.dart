import 'package:flutter/material.dart';

import '../../../models/waiting_user.dart';
import '../../../services/auth_service.dart';
import '../../../services/match_controller.dart';
import '../friend_screen.dart';
import '../match_feedback.dart';
import '../../shared/safety.dart';

class WaitingUserTile extends StatelessWidget {
  final WaitingUser user;
  final bool showDivider;

  const WaitingUserTile({
    super.key,
    required this.user,
    required this.showDivider,
  });

  Future<void> _cancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('등록을 취소할까요?'),
        content: Text('${user.name}의 등록은 매칭 전에만 취소할 수 있어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('등록 취소'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await MatchController.instance.cancel(user.id);
      messenger.showSnackBar(const SnackBar(content: Text('등록을 취소했어요.')));
    } catch (error) {
      if (!context.mounted) return;
      final message = error == ApiError.conflict
          ? '매칭 전에만 등록을 취소할 수 있어요.'
          : matchErrorMessage(error);
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: const CircleAvatar(
            backgroundColor: FriendColors.avatarGray,
            child: Icon(Icons.person, color: Colors.white),
          ),
          title: Text(user.name, style: FriendTextStyles.waitingName),
          subtitle: Text(user.phone, style: FriendTextStyles.waitingPhone),
          trailing: PopupMenuButton<String>(
            tooltip: '등록 관리',
            onSelected: (choice) =>
                choice == 'cancel' ? _cancel(context) : blockPhone(context),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'cancel', child: Text('등록 취소')),
              PopupMenuItem(value: 'block', child: Text('전화번호 차단')),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 70, color: Colors.grey[100]),
      ],
    );
  }
}
