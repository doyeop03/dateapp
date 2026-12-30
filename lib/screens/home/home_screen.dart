import '../../services/match_controller.dart';
import '../register/register_friend_screen.dart';
import '../friend/friend_screen.dart';
import '../notice/notice_screen.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/section_title.dart';

/// 홈 화면
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenMatch});
  final VoidCallback onOpenMatch;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PrivacyBanner(),
          const SizedBox(height: 25),
          ValueListenableBuilder(
            valueListenable: MatchController.instance.snapshot,
            builder: (context, data, _) {
              final summary = data.summary;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Row(
                        children: [
                          for (final (title, count) in [
                            ('매칭', summary.matchCount),
                            ('대기', summary.registeredCount),
                            ('미확인 알림', summary.unreadNotificationCount),
                          ])
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '$count',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(title),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryFriendButton(
                    text: '새로운 사람 등록하기',
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RegisterFriendScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
          ValueListenableBuilder(
            valueListenable: MatchController.instance.snapshot,
            builder: (context, data, _) =>
                data.summary.recentNotifications.isEmpty
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionTitle('최근 알림'),
                      const SizedBox(height: 12),
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: Column(
                          children: [
                            for (final notice
                                in data.summary.recentNotifications)
                              ListTile(
                                leading: Icon(
                                  notice.roomId == null
                                      ? Icons.favorite_outline
                                      : Icons.chat_outlined,
                                  color: AppColors.primary,
                                ),
                                title: Text(notice.title),
                                subtitle: Text(notice.body),
                                trailing: notice.isRead ? null : const Badge(),
                                onTap: () =>
                                    openNotice(context, notice, onOpenMatch),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
          ),
          const SectionTitle('대기중인 등록'),
          const SizedBox(height: 12),
          ValueListenableBuilder(
            valueListenable: MatchController.instance.snapshot,
            builder: (context, data, _) => data.waiting.isEmpty
                ? const Text('대기중인 등록이 없어요.')
                : FriendListCard(
                    friends: [
                      for (final user in data.waiting.take(3))
                        {'name': user.name, 'phone': user.phone},
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class PrivacyBanner extends StatelessWidget {
  const PrivacyBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.security, color: Colors.white, size: 40),
          SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('나만 볼 수 있는 등록 목록', style: AppTextStyles.bannerTitle),
                SizedBox(height: 4),
                Text(
                  '서로 등록한 뒤에도 내가 상대를 공개할 때까지 대기 목록에 남아요.',
                  style: AppTextStyles.bannerSubtitle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FriendListCard extends StatelessWidget {
  final List<Map<String, String>> friends;

  const FriendListCard({super.key, required this.friends});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: List.generate(friends.length, (index) {
          final friend = friends[index];
          final isLast = index == friends.length - 1;

          return Column(
            children: [
              FriendTile(
                name: friend['name'] ?? '',
                phone: friend['phone'] ?? '',
              ),
              if (!isLast) const Divider(height: 1),
            ],
          );
        }),
      ),
    );
  }
}

class FriendTile extends StatelessWidget {
  final String name;
  final String phone;

  const FriendTile({super.key, required this.name, required this.phone});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: AppColors.avatarGray,
        child: Icon(Icons.person, color: Colors.white),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(phone),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
