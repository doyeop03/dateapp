import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isAgreedTerms = false;
  String? _errorMessage;

  void _startGuest() {
    if (!_isAgreedTerms) {
      setState(() {
        _errorMessage = '서비스 이용약관 동의가 필요합니다.';
      });
      return;
    }

    AuthService.instance.startGuestSession();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '반가워요! 👋',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '현재는 게스트로만 이용할 수 있어요. 연락처를 선택해 이 기기에서 목록을 만들 수 있어요.\n\n휴대폰 인증, 다른 사용자와의 매칭 및 메시지 전송은 지원하지 않아요. 앱을 종료하면 목록이 사라져요.',
                style: TextStyle(fontSize: 15, color: Color(0xFF6B7280)),
              ),
              const SizedBox(height: 40),

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ],

              const SizedBox(height: 24),

              // 이용약관 동의
              GestureDetector(
                onTap: () {
                  setState(() {
                    _isAgreedTerms = !_isAgreedTerms;
                  });
                },
                child: Row(
                  children: [
                    Icon(
                      _isAgreedTerms
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: _isAgreedTerms
                          ? AppColors.primary
                          : const Color(0xFFD1D5DB),
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        '[필수] 서비스 이용약관 및 개인정보 처리방침 동의',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // 게스트로 시작하기 버튼
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _startGuest,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    '게스트로 시작하기',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
