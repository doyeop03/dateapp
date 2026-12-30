import 'package:flutter/material.dart';
import '../../services/match_controller.dart';
import '../register/register_friend_screen.dart';
import 'widgets/match_card_grid.dart';
import 'widgets/waiting_user_list_card.dart';

class FriendPage extends StatelessWidget {
  const FriendPage({super.key});

  void _openRegisterFriendScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegisterFriendScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = MatchController.instance;
    return ColoredBox(
      color: FriendColors.background,
      child: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            controller.snapshot,
            controller.loadState,
          ]),
          builder: (context, _) {
            final snapshot = controller.snapshot.value;
            final state = controller.loadState.value;
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FriendSectionTitle('매칭 성공'),
                  const SizedBox(height: 15),
                  if (state.loading) const LinearProgressIndicator(),
                  if (state.failed)
                    TextButton.icon(
                      onPressed: controller.refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('목록을 불러오지 못했어요. 다시 시도'),
                    ),
                  if (snapshot.matches.isNotEmpty)
                    MatchCardGrid(matches: snapshot.matches)
                  else if (!state.loading && !state.failed)
                    const _EmptyList('서로 번호를 등록하면 여기에 표시돼요.'),
                  const SizedBox(height: 25),
                  PrimaryFriendButton(
                    text: '새로운 사람 등록하기',
                    onPressed: () => _openRegisterFriendScreen(context),
                  ),
                  const SizedBox(height: 30),
                  const FriendSectionTitle('대기중'),
                  const SizedBox(height: 15),
                  if (snapshot.waiting.isNotEmpty)
                    WaitingUserListCard(users: snapshot.waiting)
                  else if (!state.loading && !state.failed)
                    const _EmptyList('대기중인 등록이 없어요.'),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.grey, fontSize: 13),
    ),
  );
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
