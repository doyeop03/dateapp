import '../../services/match_service.dart';
import '../../models/waiting_user.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../widgets/section_title.dart';

/// 홈 화면
class HomeScreen extends StatelessWidget {
  final List<WaitingUser>? registered;
  final int matches;
  final VoidCallback? refresh;
  const HomeScreen({
    super.key,
    this.registered,
    this.matches = 0,
    this.refresh,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (registered == null)
            const PrivacyBanner()
          else
            Card(
              color: AppColors.primary,
              child: ListTile(
                leading: const Icon(Icons.favorite, color: Colors.white),
                title: Text(
                  '등록 ${registered!.length}명 · 매칭 $matches건',
                  style: AppTextStyles.bannerTitle,
                ),
                subtitle: const Text(
                  '친구추가 탭에서 등록과 매칭을 확인하세요.',
                  style: AppTextStyles.bannerSubtitle,
                ),
                trailing: IconButton(
                  onPressed: refresh,
                  tooltip: '새로고침',
                  icon: const Icon(Icons.refresh, color: Colors.white),
                ),
              ),
            ),

          const SizedBox(height: 25),
          const SectionTitle('등록한 친구'),
          const SizedBox(height: 12),
          if (registered != null)
            registered!.isEmpty
                ? const Text('아직 등록한 친구가 없어요.')
                : FriendListCard(
                    friends: [
                      for (final user in registered!.take(3))
                        {'name': user.name, 'phone': user.phone},
                    ],
                  )
          else
            ValueListenableBuilder(
              valueListenable: MatchService.instance.waitingUsersNotifier,
              builder: (context, users, _) => users.isEmpty
                  ? const Text('아직 등록한 친구가 없어요.')
                  : FriendListCard(
                      friends: [
                        for (final user in users.take(3))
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
                Text('이 기기에서만 보이는 목록', style: AppTextStyles.bannerTitle),
                SizedBox(height: 4),
                Text(
                  '상대방에게 전달되지 않아요.\n앱을 종료하면 목록이 사라져요.',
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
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
