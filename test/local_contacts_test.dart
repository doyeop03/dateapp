import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/services/auth_service.dart';
import 'package:my_test_app/services/match_service.dart';
import 'package:my_test_app/services/mock_auth_backend.dart';
import 'package:my_test_app/services/match_controller.dart';

void main() {
  test('국가번호 정규화와 항목별 결과, 요청 분할, 무제한 등록 및 재시도', () async {
    final backend = MockMatchService(latency: Duration.zero);
    await backend.useFixture(MockAuthBackend.fixtures['A']!);
    final ctrl = MatchController(backend);
    await ctrl.loadProfile();
    addTearDown(ctrl.logout);
    final contacts = [
      const RegistrationInput('010 0000 0002', label: '내 연락처'),
      const RegistrationInput('+82 10-0000-0002', label: '중복'),
      const RegistrationInput('01000000001', label: '본인'),
      const RegistrationInput('00', label: '오류'),
      for (int i = 100; i < 205; i++)
        RegistrationInput(
          '0100000${i.toString().padLeft(4, '0')}',
          label: '가상 $i',
        ),
    ];
    final results = await ctrl.register(contacts);
    expect(results.take(4), [
      RegistrationOutcome.registered,
      RegistrationOutcome.duplicate,
      RegistrationOutcome.ownNumber,
      RegistrationOutcome.invalidNumber,
    ]);
    expect(ctrl.snapshot.value.waiting, hasLength(106));
    expect(ctrl.snapshot.value.waiting.last.phone, '010-****-0002');
    expect(ctrl.snapshot.value.rooms, isEmpty);
    expect(ctrl.snapshot.value.matches, isEmpty);
    await expectLater(
      backend.listMyRegistrations(limit: 51),
      throwsA(ApiError.invalidInput),
    );
    backend.failNextLoad = true;
    await ctrl.resume();
    expect(ctrl.loadState.value.failed, isTrue);
    await ctrl.resume();
    expect(ctrl.loadState.value.failed, isFalse);
    expect(ctrl.snapshot.value.waiting, hasLength(106));
    await ctrl.logout();
    expect(ctrl.snapshot.value.waiting, isEmpty);
    expect(ctrl.snapshot.value.rooms, isEmpty);
  });
}
