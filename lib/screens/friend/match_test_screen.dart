import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/match_controller.dart';
import '../../services/mock_auth_backend.dart';
import '../../models/match_item.dart';
import 'match_feedback.dart';
import 'widgets/match_card_grid.dart';

/// 디버그에서만 일반 등록·공개·채팅 흐름을 점검할 수 있는 화면입니다.
class MatchTestScreen extends StatefulWidget {
  const MatchTestScreen({super.key});

  @override
  State<MatchTestScreen> createState() => _MatchTestScreenState();
}

class _MatchTestScreenState extends State<MatchTestScreen> {
  final _controller = MatchController.instance;
  bool _working = false;

  Future<void> _run(Future<void> Function() command, String success) async {
    if (_working || !_controller.hasTestTools) return;
    setState(() => _working = true);
    var message = success;
    try {
      await command();
    } catch (error) {
      message = matchErrorMessage(error);
    }
    if (!mounted) return;
    setState(() => _working = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('테스트 데이터를 초기화할까요?'),
        content: const Text('이 앱 실행에서 만든 모든 Mock 등록·매칭·알림·채팅방이 초기화돼요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _run(
        () => _controller.runTest((mock) => mock.resetTestData()),
        '테스트 데이터를 초기화했어요.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode || !_controller.hasTestTools) {
      return const SizedBox.shrink();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('매칭 테스트')),
      body: ValueListenableBuilder(
        valueListenable: _controller.snapshot,
        builder: (context, snapshot, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('가상 테스트 계정 전환'),
            Wrap(
              children: [
                for (final entry in MockAuthBackend.fixtures.entries)
                  TextButton(
                    onPressed: _working
                        ? null
                        : () => _run(
                            () => _controller.switchTestAccount(entry.value),
                            '테스트 계정을 변경했어요.',
                          ),
                    child: Text(
                      '${entry.key} · ${entry.value.substring(entry.value.length - 4)}',
                    ),
                  ),
              ],
            ),
            const Text('상대 등록을 먼저 재현한 뒤 각자 카드를 공개하면 채팅이 열려요.'),
            TextButton(
              onPressed: _working
                  ? null
                  : () => _run(() async {
                      (_controller.api as MockMatchService).failNextLoad = true;
                      await _controller.resume();
                    }, '뒤로 이동해 목록을 다시 불러오세요.'),
              child: const Text('조회 실패 시뮬레이션'),
            ),
            const SizedBox(height: 16),
            if (_working) const LinearProgressIndicator(),
            if (_controller.loadState.value.failed)
              TextButton(
                onPressed: _controller.resume,
                child: const Text('불러오기 실패 · 다시 시도'),
              ),
            if (snapshot.waiting.isEmpty) const Text('대기중인 등록이 없어요.'),
            for (final user in snapshot.waiting)
              ListTile(
                title: Text(user.name),
                subtitle: Text(user.phone),
                trailing: TextButton(
                  onPressed: _working
                      ? null
                      : () => _run(
                          () => _controller.runTest(
                            (mock) => mock.simulateReciprocal(user.id),
                          ),
                          '상호 등록으로 매칭과 알림이 생성됐어요.',
                        ),
                  child: const Text('매칭 시뮬레이션'),
                ),
              ),
            const SizedBox(height: 16),
            Text('알림 ${snapshot.notifications.length}개'),
            for (final card in snapshot.matches)
              if (card.state != CardState.restricted && !card.canChat)
                OutlinedButton(
                  onPressed: _working
                      ? null
                      : () => _run(
                          () => _controller.runTest(
                            (mock) => mock.simulateReveal(card.id),
                          ),
                          '가상 상대의 공개 요청을 처리했어요.',
                        ),
                  child: Text(
                    '카드 ${snapshot.matches.indexOf(card) + 1} · 상대 측 공개',
                  ),
                ),
            const SizedBox(height: 8),
            if (snapshot.matches.isNotEmpty)
              MatchCardGrid(matches: snapshot.matches),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _working ? null : _reset,
              child: const Text('테스트 데이터 초기화'),
            ),
          ],
        ),
      ),
    );
  }
}
