import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'otp_verify_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: const [
                _Logo(),
                SizedBox(height: 40),
                OtpVerifyScreen(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.all(Radius.circular(28)),
          ),
          child: SizedBox.square(
            dimension: 92,
            child: Icon(
              Icons.favorite_rounded,
              size: 44,
              color: AppColors.primary,
            ),
          ),
        ),
        SizedBox(height: 14),
        Text(
          'SIG',
          style: TextStyle(
            color: AppColors.textDark,
            fontSize: 54,
            fontWeight: FontWeight.w800,
            letterSpacing: 5,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
