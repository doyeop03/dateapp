import 'package:flutter/material.dart';
import '../../models/match_item.dart';
import '../../models/waiting_user.dart';
import '../../services/match_service.dart';
import '../register/register_friend_screen.dart';
import 'widgets/match_card_grid.dart';
import 'widgets/waiting_user_list_card.dart';

class FriendPage extends StatelessWidget {
  const FriendPage({super.key});

  void _openRegisterFriendScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RegisterFriendScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: FriendColors.background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FriendSectionTitle('매칭'),
            const SizedBox(height: 15),
            ValueListenableBuilder<List<MatchItem>>(
              valueListenable: MatchService.instance.matchesNotifier,
              builder: (context, matches, child) {
                if (matches.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(24),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text(
                        '게스트 모드에서는 매칭을 지원하지 않아요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ),
                  );
                }
                return MatchCardGrid(matches: matches);
              },
            ),
            const SizedBox(height: 25),
            PrimaryFriendButton(
              text: '새로운 사람 등록하기',
              onPressed: () => _openRegisterFriendScreen(context),
            ),
            const SizedBox(height: 30),
            const FriendSectionTitle('이 기기의 등록 목록'),
            const SizedBox(height: 15),
            ValueListenableBuilder<List<WaitingUser>>(
              valueListenable: MatchService.instance.waitingUsersNotifier,
              builder: (context, waitingUsers, child) {
                if (waitingUsers.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(24),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text(
                        '등록한 번호가 없어요.',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ),
                  );
                }
                return WaitingUserListCard(users: waitingUsers);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class FriendColors {
  static const primary = Color(0xFFD45D65);
  static const background = Color(0xFFF8F9FE);
  static const textDark = Color(0xFF2D3E50);
  static const matchCardBackground = Color(0xFFFFF3F4);
  static const matchCardBorder = Color(0xFFFFE4E6);
  static const avatarGray = Color(0xFFE0E0E0);
  static const textGray = Colors.grey;
}

class FriendTextStyles {
  static const sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: FriendColors.textDark,
  );

  static const buttonText = TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontWeight: FontWeight.bold,
  );

  static const matchPrivateText = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.bold,
  );

  static const matchDateText = TextStyle(
    color: FriendColors.textGray,
    fontSize: 11,
  );

  static const revealText = TextStyle(
    color: FriendColors.primary,
    fontSize: 11,
  );

  static const waitingName = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.bold,
    color: FriendColors.textDark,
  );

  static const waitingPhone = TextStyle(
    fontSize: 13,
    color: FriendColors.textGray,
  );
}

class FriendSectionTitle extends StatelessWidget {
  final String title;
  const FriendSectionTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(title, style: FriendTextStyles.sectionTitle);
  }
}

class PrimaryFriendButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const PrimaryFriendButton({
    super.key,
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: FriendColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
        onPressed: onPressed,
        child: Text(text, style: FriendTextStyles.buttonText),
      ),
    );
  }
}
