import 'package:my_test_app/screens/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/screens/auth/otp_verify_screen.dart';
import 'package:my_test_app/services/local_sig_api.dart';
import 'package:my_test_app/models/waiting_user.dart';

class FakeApi extends LocalSigApi {
  @override
  Future<List<RoomSummary>> rooms() async => [];
  String name = '박상우';
  @override
  Future<AccountProfile> profile() async =>
      AccountProfile(name, '01000000002', joinedAt: DateTime(2026, 12, 28));
  @override
  Future<AccountProfile> rename(String value) async {
    name = value;
    return profile();
  }

  @override
  Future<List<SignalCard>> matchCards() async => [
    const SignalCard('m', 'HIDDEN'),
  ];
  @override
  Future<String> requestCode(String phone) async => phone;
  @override
  Future<bool> verify(String challengeId, String code) async {
    if (code != '123456') throw '인증번호 오류';
    return challengeId == '01000000003';
  }

  String? submitted;
  @override
  Future<void> signup(String name) async {
    submitted = name;
  }

  @override
  Future<List<WaitingUser>> registrations() async => [];
}

void main() {
  testWidgets('로그인 화면에서 전화 인증 열기', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.tap(find.text('개발용 · 전화번호 로그인'));
    await tester.pumpAndSettle();
    expect(find.text('인증번호 요청'), findsOneWidget);
  });
  for (final number in ['01000000003', '01000000002']) {
    testWidgets('전화 인증 $number', (tester) async {
      final api = FakeApi();
      await tester.pumpWidget(MaterialApp(home: OtpVerifyScreen(client: api)));
      await tester.enterText(find.byType(TextField), number);
      await tester.tap(find.text('인증번호 요청'));
      await tester.pumpAndSettle();
      for (final code in ['000000', '123456']) {
        await tester.enterText(find.byType(TextField).last, code);
        await tester.tap(find.text('로그인'));
        await tester.pumpAndSettle();
        if (code == '000000') expect(find.text('인증번호 오류'), findsOneWidget);
      }
      expect(
        find.text('등록한 친구'),
        number.endsWith('3') ? findsOneWidget : findsNothing,
      );
      if (number.endsWith('2')) {
        expect(find.text('회원가입'), findsOneWidget);
        final button = find.widgetWithText(FilledButton, '가입 완료');
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(find.byType(TextField), ' 시은이 ');
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.tap(find.byType(Checkbox).last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(api.submitted, '시은이');
        expect(find.text('등록한 친구'), findsOneWidget);
      }
      await tester.tap(find.text('채팅'));
      await tester.pumpAndSettle();
      expect(find.text('아직 열린 채팅방이 없어요.'), findsOneWidget);
      await tester.tap(find.text('설정'));
      await tester.pumpAndSettle();
      expect(find.text('박상우님!'), findsOneWidget);
      expect(find.text('로그아웃'), findsOneWidget);
      expect(find.text('010-****-0002'), findsOneWidget);
      expect(find.textContaining('가입일 · 2026년'), findsOneWidget);
      await tester.tap(find.text('이름 수정'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '저장'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), ' 상우 ');
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.text('상우님!'), findsOneWidget);
      await tester.ensureVisible(find.text('내 정보 새로고침'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('내 정보 새로고침'));
      await tester.pumpAndSettle();
      expect(find.text('상우님!'), findsOneWidget);
    });
  }
}
