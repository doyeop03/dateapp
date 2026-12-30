import '../models/user_profile.dart';

/// AUTH01~04, Q01, M01~02, M08~09, M15. 인증 주체는 구현체의 세션으로 결정합니다.
abstract interface class AuthBackend {
  Future<PhoneVerification> requestPhoneCode(String phone);
  Future<void> verifyPhoneCode({
    required String challengeId,
    required String code,
  });
  Future<bool> restoreSession();
  Future<void> signOut();
  Future<ProfileState> getMyProfile();
  Future<UserProfile> createMyProfile({
    String? displayName,
    required String termsVersion,
    required String privacyVersion,
    required String requestId,
  });
  Future<UserProfile> updateMyProfile({
    String? displayName,
    bool? pushMatch,
    bool? pushMessage,
  });
  Future<void> upsertPushDevice({
    required String deviceId,
    required String token,
    required String platform,
  });
  Future<void> removePushDevice(String deviceId);
  Future<String> requestAccountDeletion({required String requestId});
}

class PhoneVerification {
  const PhoneVerification({
    required this.challengeId,
    required this.resendAfterSeconds,
    this.testCode,
  });
  final String challengeId;
  final int resendAfterSeconds;
  final String? testCode;
}

enum ApiError implements Exception {
  unauthenticated,
  profileRequired,
  ineligible,
  invalidInput,
  invalidCode,
  codeExpired,
  rateLimited,
  notFound,
  forbidden,
  conflict,
  chatUnavailable,
  serviceUnavailable,
  internalError;

  String get message => switch (this) {
    unauthenticated => '인증이 만료됐어요. 다시 로그인해 주세요.',
    profileRequired => '가입을 완료해 주세요.',
    ineligible => '이용 자격 확인이 필요해요.',
    invalidInput => '입력한 내용을 확인해 주세요.',
    invalidCode => '인증번호가 일치하지 않아요.',
    codeExpired => '인증번호가 만료됐어요. 새 인증번호를 요청해 주세요.',
    rateLimited => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
    notFound => '항목을 찾을 수 없어요. 목록을 새로고침해 주세요.',
    forbidden => '이 작업을 수행할 권한이 없어요.',
    conflict => '상태가 변경됐어요. 새로고침 후 다시 시도해 주세요.',
    chatUnavailable => '종료되었거나 이용할 수 없는 채팅방이에요.',
    serviceUnavailable || internalError => '일시적인 오류예요. 다시 시도해 주세요.',
  };
}

class RetryAfter implements Exception {
  const RetryAfter(this.seconds);
  final int seconds;
}

class PushPermissionDenied implements Exception {
  const PushPermissionDenied();
}

String errorText(Object error) => switch (error) {
  PushPermissionDenied() => '기기 설정에서 SIG 알림을 허용해 주세요.',
  ApiError e => e.message,
  RetryAfter e => '${e.seconds}초 뒤 다시 시도해 주세요.',
  _ => '일시적인 오류예요. 다시 시도해 주세요.',
};
