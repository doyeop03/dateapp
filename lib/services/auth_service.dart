import 'auth_backend.dart';
export 'auth_backend.dart';

/// 앱이 사용하는 인증 계약입니다. 세션 복원 방식은 인증 어댑터가 담당합니다.
abstract interface class AuthService implements AuthBackend {}
