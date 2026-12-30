import '../../services/auth_backend.dart';
import '../../services/match_service.dart';

String matchErrorMessage(Object error) => errorText(error);
String registrationMessage(RegistrationOutcome outcome) => switch (outcome) {
  RegistrationOutcome.registered => '등록했어요.',
  RegistrationOutcome.duplicate => '이미 등록한 번호예요.',
  RegistrationOutcome.ownNumber => '내 전화번호는 등록할 수 없어요.',
  RegistrationOutcome.invalidNumber => '올바른 전화번호를 입력해 주세요.',
  RegistrationOutcome.notAllowed => '개발용 가상 번호와 입력 내용을 확인해 주세요.',
};
