import 'package:flutter/material.dart';
import '../../main.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import 'login_screen.dart';
import 'profile_setup_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserProfile?>(
      valueListenable: AuthService.instance.currentUserNotifier,
      builder: (context, user, child) {
        // 1. 미로그인 상태 -> 로그인 화면
        if (user == null) {
          return const LoginScreen();
        }

        // 2. 로그인 성공했으나 프로필 미작성 -> 프로필 입력 화면
        if (!user.isProfileComplete) {
          return const ProfileSetupScreen();
        }

        // 3. 인증 및 프로필 작성 완료 -> 메인 화면(홈)
        return const MainNavigation();
      },
    );
  }
}
