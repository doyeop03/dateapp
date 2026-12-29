import '../safety.dart';
import '../../services/local_sig_api.dart';
import '../../services/match_service.dart';
import 'package:flutter/material.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';

class MyPage extends StatelessWidget {
  final ({
    String name,
    String phone,
    String dateLabel,
    Future<void> Function(String) rename,
    VoidCallback refresh,
    int count,
    int matches,
    VoidCallback logout,
  })?
  account;
  final LocalSigApi? api;
  const MyPage({super.key, this.api, this.account});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: AuthService.instance.currentUserNotifier,
      builder: (context, user, child) {
        final nickname =
            account?.name ??
            (user?.nickname.isNotEmpty == true ? user!.nickname : '회원');

        final initialLetter = nickname.isNotEmpty
            ? nickname.characters.first
            : '유';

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
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nickname,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  account?.phone ?? '게스트',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                                if (account != null)
                                  Text(
                                    account!.dateLabel,
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (account == null)
                                  Text(
                                    '${user?.gender} · ${user?.age}세',
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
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
                          final matches =
                              account?.matches ??
                              service.matchesNotifier.value.length;
                          return Row(
                            children: [
                              _buildStatBox(
                                '${account?.count ?? (service.waitingUsersNotifier.value.length + matches)}',
                                account == null ? '등록한 번호' : '대기 목록',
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
                  if (account != null) ...[
                    if (api != null)
                      _buildSettingTile(Icons.block, '차단 관리', () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => BlockList(api!)),
                        );
                        if (context.mounted) account!.refresh();
                      }),
                    _buildSettingTile(Icons.edit_outlined, '이름 수정', () async {
                      final result = await showDialog<bool>(
                        context: context,
                        barrierDismissible: false,
                        builder: (_) => _RenameDialog(
                          name: account!.name,
                          save: account!.rename,
                        ),
                      );
                      if (!context.mounted) return;
                      if (result == false) account!.refresh();
                      if (result == true) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('이름을 변경했어요.')),
                        );
                      }
                    }),
                    _buildSettingTile(
                      Icons.refresh,
                      '내 정보 새로고침',
                      account!.refresh,
                    ),
                    _buildSettingTile(Icons.logout, '로그아웃', () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('로그아웃할까요?'),
                          content: const Text('등록 목록과 대화는 서버에 남아 있어요.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('취소'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('로그아웃'),
                            ),
                          ],
                        ),
                      );
                      if (yes == true && context.mounted) account!.logout();
                    }),
                  ] else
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

class _RenameDialog extends StatefulWidget {
  final String name;
  final Future<void> Function(String) save;
  const _RenameDialog({required this.name, required this.save});
  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late String value = widget.name;
  bool busy = false;
  String? error;
  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(value.trim());
      if (mounted) Navigator.pop(context, true);
    } on SessionExpired {
      if (mounted) Navigator.pop(context, false);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '저장 결과를 확인하지 못했어요. 내 정보를 새로고침해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = value.trim();
    final valid = name.isNotEmpty && name.length <= 30 && name != widget.name;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: const Text('이름 수정'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('상대방이 저장한 내 별칭은 바뀌지 않아요.'),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: widget.name,
                autofocus: true,
                enabled: !busy,
                maxLength: 30,
                onChanged: (text) => setState(() => value = text),
                onFieldSubmitted: (_) {
                  if (valid) submit();
                },
                decoration: InputDecoration(
                  labelText: '이름',
                  errorText: name.isEmpty
                      ? '이름을 입력해 주세요.'
                      : name.length > 30
                      ? '이름을 더 짧게 입력해 주세요.'
                      : null,
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: valid && !busy ? submit : null,
            child: Text(busy ? '저장 중…' : '저장'),
          ),
        ],
      ),
    );
  }
}
