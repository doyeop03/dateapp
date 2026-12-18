import '../../services/match_service.dart';
import 'package:flutter/material.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';

class MyPage extends StatelessWidget {
  const MyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: AuthService.instance.currentUserNotifier,
      builder: (context, user, child) {
        final nickname = user?.nickname.isNotEmpty == true
            ? user!.nickname
            : '회원';

        final initialLetter = nickname.isNotEmpty ? nickname[0] : '유';

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FE),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '안녕하세요,',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                Text(
                  '$nickname님!',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3E50),
                  ),
                ),
                const SizedBox(height: 20),

                // 1. 프로필 카드 섹션
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(8),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 35,
                            backgroundColor: const Color(0xFFD45D65),
                            child: Text(
                              initialLetter,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nickname,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Text(
                                '게스트',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${user?.gender} · ${user?.age}세',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          MatchService.instance.waitingUsersNotifier,
                          MatchService.instance.matchesNotifier,
                        ]),
                        builder: (context, _) {
                          final service = MatchService.instance;
                          final matches = service.matchesNotifier.value.length;
                          return Row(
                            children: [
                              _buildStatBox(
                                '${service.waitingUsersNotifier.value.length + matches}',
                                '등록한 번호',
                                const Color(0xFFFFF3F4),
                                const Color(0xFFD45D65),
                              ),
                              const SizedBox(width: 15),
                              _buildStatBox(
                                '$matches',
                                '매칭 성공',
                                const Color(0xFFF0F6FF),
                                const Color(0xFF5C78D6),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),

                _buildSettingGroup([
                  _buildSettingTile(Icons.logout, '게스트 세션 종료', () {
                    _showLogoutDialog(context);
                  }),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('게스트 세션 종료'),
        content: const Text('게스트 세션을 종료하면 프로필과 등록 목록이 사라져요. 종료할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              AuthService.instance.logout();
            },
            child: const Text(
              '게스트 세션 종료',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  // 상단 통계 박스 위젯
  Widget _buildStatBox(
    String count,
    String label,
    Color bgColor,
    Color textColor,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: textColor.withAlpha(179)),
            ),
          ],
        ),
      ),
    );
  }

  // 설정 메뉴 그룹 (둥근 모서리 컨테이너)
  Widget _buildSettingGroup(List<Widget> tiles) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(children: tiles),
    );
  }

  // 개별 설정 타일
  Widget _buildSettingTile(IconData icon, String title, VoidCallback? onTap) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: Colors.grey),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
      onTap: onTap,
    );
  }
}
