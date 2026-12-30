import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/main.dart';
import 'package:my_test_app/screens/friend/widgets/match_card.dart';
import 'package:my_test_app/screens/chat/chat_detail_screen.dart';
import 'package:my_test_app/services/mock_auth_backend.dart';
import 'package:my_test_app/services/match_controller.dart';

void main() {
  testWidgets('상대 등록 테스트에서 양쪽 공개 후 채팅으로 이동', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final backend = MockMatchService(latency: Duration.zero);
    final ctrl = MatchController(backend);
    MatchController.instance = ctrl;
    addTearDown(ctrl.logout);
    await backend.useFixture(MockAuthBackend.fixtures['A']!);
    await tester.pumpWidget(const SigApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.person_add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새로운 사람 등록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전화번호 직접 입력'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '01000000002');
    await tester.enterText(find.byType(TextFormField).at(1), '테스트 별칭');
    await tester.tap(find.text('등록 확인'));
    await tester.pumpAndSettle();
    expect(find.text('테스트 별칭'), findsOneWidget);

    Future<void> requestCancel() async {
      await tester.ensureVisible(find.byTooltip('등록 관리'));
      await tester.tap(find.byTooltip('등록 관리'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('등록 취소'));
      await tester.pumpAndSettle();
    }

    await requestCancel();
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('매칭 테스트'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매칭 시뮬레이션'));
    await tester.pumpAndSettle();
    expect(find.text('알림 1개'), findsOneWidget);
    expect(find.text('비공개'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MatchCard),
        matching: find.text('테스트 별칭'),
      ),
      findsNothing,
    );
    expect(ctrl.snapshot.value.waiting.single.name, '테스트 별칭');
    expect(find.text('채팅하기'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await requestCancel();
    await tester.tap(find.text('등록 취소'));
    await tester.pumpAndSettle();
    expect(find.textContaining('매칭 전에만'), findsOneWidget);
    expect(find.text('테스트 별칭'), findsOneWidget);
    expect(find.byTooltip('등록 관리'), findsOneWidget);
    await tester.ensureVisible(find.text('비공개'));
    await tester.tap(find.text('비공개'));
    await tester.pumpAndSettle();
    expect(find.text('상대 공개'), findsOneWidget);
    await tester.tap(find.byTooltip('알림 1개'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ctrl.snapshot.value.notifications.single.title));
    await tester.pumpAndSettle();
    expect(ctrl.snapshot.value.summary.unreadNotificationCount, 0);
    await tester.tap(find.text('상대 공개'));
    await tester.pumpAndSettle();
    expect(find.text('테스트 별칭'), findsOneWidget);
    expect(ctrl.snapshot.value.waiting, isEmpty);
    expect(find.byTooltip('등록 관리'), findsNothing);
    expect(find.text('+821000000020'), findsNothing);
    expect(find.text('채팅하기'), findsNothing);
    await ctrl.runTest(
      (mock) => mock.simulateReveal(ctrl.snapshot.value.matches.single.id),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('채팅하기'));
    await tester.tap(find.text('채팅하기'));
    await tester.pumpAndSettle();
    expect(find.byType(ChatDetailScreen), findsOneWidget);
    expect(find.text('첫 메시지를 보내 보세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '반가워요');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(find.text('반가워요'), findsOneWidget);
  });
}
