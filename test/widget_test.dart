import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/main.dart';
import 'package:my_test_app/services/match_controller.dart';
import 'package:my_test_app/services/mock_auth_backend.dart';

void main() {
  late MatchController ctrl;
  setUp(() {
    ctrl = MatchController(MockMatchService(latency: Duration.zero));
    MatchController.instance = ctrl;
  });
  tearDown(() => ctrl.logout());

  testWidgets('인증번호 실패 후 기존 사용자 홈으로 로그인, 로그아웃', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const SigApp());
    await tester.pumpAndSettle();
    expect(find.text('SIG'), findsOneWidget);
    expect(find.textContaining('카카오'), findsNothing);
    await tester.enterText(find.byType(TextFormField), '010-0000-0001');
    await tester.tap(find.text('인증번호 받기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '000000');
    await tester.tap(find.text('인증하기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('일치하지'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('인증하기'));
    await tester.pumpAndSettle();
    expect(find.byType(MainNavigation), findsOneWidget);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('010-****-0001'), findsOneWidget);
    await tester.ensureVisible(find.text('로그아웃'));
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('인증번호 받기'), findsOneWidget);
  });

  testWidgets('신규 가입은 동의, 별도 적격성 검사를 거쳐야 합니다', (tester) async {
    await tester.pumpWidget(const SigApp());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '01000000004');
    await tester.tap(find.text('인증번호 받기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('인증하기'));
    await tester.pumpAndSettle();
    expect(find.text('회원가입'), findsOneWidget);
    await tester.tap(find.text('가입 완료'));
    await tester.pumpAndSettle();
    expect(find.text('필수 항목에 동의해 주세요.'), findsOneWidget);
    for (final tile in find.byType(CheckboxListTile).evaluate().toList()) {
      await tester.tap(find.byWidget(tile.widget));
      await tester.pump();
    }
    await tester.tap(find.text('가입 완료'));
    await tester.pumpAndSettle();
    expect(find.byType(MainNavigation), findsNothing);
    await tester.tap(find.textContaining('Mock 성인'));
    await tester.pumpAndSettle();
    expect(find.byType(MainNavigation), findsOneWidget);
  });
}
