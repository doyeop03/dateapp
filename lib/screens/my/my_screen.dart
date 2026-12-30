import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../services/match_controller.dart';
import '../shared/actions.dart';
import '../shared/safety.dart';

class MyPage extends StatelessWidget {
  const MyPage({super.key});
  @override
  Widget build(BuildContext context) {
    final ctrl = MatchController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.snapshot, ctrl.profile]),
      builder: (context, _) {
        final user = ctrl.profile.value?.profile;
        if (user == null) return const SizedBox.shrink();
        final summary = ctrl.snapshot.value.summary;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('내 계정', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Card(
              color: Colors.white,
              elevation: 0,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.primary,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName ?? '이름 미입력',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(user.maskedPhone),
                              Text(
                                '가입일  ${MaterialLocalizations.of(context).formatMediumDate(user.createdAt.toLocal())}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '이름 수정',
                          onPressed: () => _editName(context, user.displayName),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        for (final (title, count, color) in [
                          ('대기 등록', summary.registeredCount, AppColors.primary),
                          ('매칭', summary.matchCount, AppColors.blue),
                        ])
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.all(4),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: color.withAlpha(16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$count',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(title),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              child: Column(
                children: [
                  for (final (match, label, value) in [
                    (true, '매칭 푸시 알림', user.pushMatch),
                    (false, '새 메시지 푸시 알림', user.pushMessage),
                  ])
                    SwitchListTile(
                      title: Text(label),
                      value: value,
                      activeThumbColor: AppColors.primary,
                      onChanged: (enabled) async {
                        await perform(context, () async {
                          if (enabled) await ctrl.syncPush(ask: true);
                          await ctrl.updateProfile(
                            match: match ? enabled : null,
                            message: match ? null : enabled,
                          );
                        });
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.block),
                    title: const Text('차단 관리'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const _BlockPage()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('로그아웃'),
                    onTap: () async {
                      if (await confirm(context, '로그아웃', '로그아웃할까요?', '로그아웃') &&
                          context.mounted) {
                        await perform(context, ctrl.logout);
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_remove_outlined),
                    title: const Text('회원 탈퇴'),
                    onTap: () => deleteAccount(context),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editName(BuildContext context, String? name) async {
    var value = name ?? '';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('본인 이름 수정'),
        content: TextFormField(
          initialValue: value,
          onChanged: (v) => value = v,
          maxLength: 50,
          decoration: const InputDecoration(
            labelText: '본인 이름 (선택)',
            helperText: '이름은 상대에게 표시되지 않아요.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          BusyButton('저장', () async {
            await MatchController.instance.updateProfile(name: value.trim());
            if (context.mounted) Navigator.pop(context);
          }),
        ],
      ),
    );
  }
}

class _BlockPage extends StatelessWidget {
  const _BlockPage();
  @override
  Widget build(BuildContext context) {
    final ctrl = MatchController.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('차단 관리')),
      body: ValueListenableBuilder(
        valueListenable: ctrl.snapshot,
        builder: (context, data, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            OutlinedButton.icon(
              onPressed: () => blockPhone(context),
              icon: const Icon(Icons.block),
              label: const Text('전화번호 차단'),
            ),
            const SizedBox(height: 16),
            if (data.blocks.isEmpty) const Center(child: Text('차단한 번호가 없어요.')),
            for (final block in data.blocks)
              ListTile(
                title: Text(block.label),
                subtitle: Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatShortDate(block.createdAt.toLocal()),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    if (await confirm(
                          context,
                          '차단 해제',
                          '차단을 해제해도 이전 매칭과 대화는 복구되지 않아요.',
                          '차단 해제',
                        ) &&
                        context.mounted) {
                      await perform(
                        context,
                        () => ctrl.write(
                          ('unblock', block.id),
                          (id) =>
                              ctrl.api.unblockContact(block.id, requestId: id),
                        ),
                      );
                    }
                  },
                  child: const Text('차단 해제'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
