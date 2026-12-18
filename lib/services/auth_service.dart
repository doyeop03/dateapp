import 'match_service.dart';
import 'chat_service.dart';
import 'package:flutter/foundation.dart';
import '../models/user_profile.dart';

/// 앱 전체 인증 상태 및 사용자 정보 관리를 수행하는 싱글톤 서비스
class AuthService {
  static final AuthService instance = AuthService._internal();
  AuthService._internal();

  /// 현재 로그인된 유저 프로필 상태 (ChangeNotifier/ValueNotifier)
  final ValueNotifier<UserProfile?> currentUserNotifier =
      ValueNotifier<UserProfile?>(null);

  UserProfile? get currentUser => currentUserNotifier.value;
  // This profile has no verified identity and cannot access remote accounts.
  void startGuestSession() {
    clearSession();
    currentUserNotifier.value = UserProfile(
      id: 'guest_${DateTime.now().microsecondsSinceEpoch}',
      phoneNumber: '',
    );
  }

  void clearSession() {
    MatchService.instance.clear();
    ChatService.instance.chatRoomsNotifier.value = [];
    currentUserNotifier.value = null;
  }

  /// 프로필 데이터 등록/업데이트
  Future<bool> updateProfile({
    required String nickname,
    required int age,
    required String gender,
    required String bio,
    String? profileImageUrl,
  }) async {
    final user = currentUser;
    if (user == null) return false;

    currentUserNotifier.value = user.copyWith(
      nickname: nickname,
      age: age,
      gender: gender,
      bio: bio,
      profileImageUrl: profileImageUrl,
      isProfileComplete: true,
    );
    return true;
  }

  /// 로그아웃
  Future<void> logout() async {
    clearSession();
  }
}
