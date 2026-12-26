import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/phone_number.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/match_controller.dart';
import '../../services/mock_auth_backend.dart';

/// 로그인과 탈퇴 재인증이 공통으로 사용하는 SMS 입력 단계입니다.
class OtpVerifyScreen extends StatefulWidget {
  const OtpVerifyScreen({super.key, this.reauthenticate = false});
  final bool reauthenticate;
  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final controller = MatchController.instance;
  final phone = TextEditingController(), code = TextEditingController();
  PhoneVerification? challenge;
  String? error;
  bool busy = false;
  Timer? _timer;
  int remaining = 0;

  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _count(int seconds) {
    _timer?.cancel();
    remaining = seconds;
    if (remaining <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => remaining--);
      if (remaining <= 0) timer.cancel();
    });
  }

  Future<void> _run({bool resend = false}) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final number = normalizePhone(phone.text);
    final current = challenge;
    if (number == null) {
      setState(() => error = '국가번호를 포함한 휴대폰 번호를 확인해 주세요.');
      return;
    }
    if (current != null && !resend && code.text.length != 6) {
      setState(() => error = '인증번호 6자리를 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (current == null || resend) {
        final result = await controller.api.requestPhoneCode(number);
        if (!mounted) return;
        code.clear();
        challenge = result;
        _count(result.resendAfterSeconds);
      } else if (widget.reauthenticate) {
        await controller.api.verifyPhoneCode(
          challengeId: current.challengeId,
          code: code.text,
        );
        if (mounted) Navigator.pop(context, true);
      } else {
        await controller.verify(current.challengeId, code.text);
      }
    } catch (e) {
      if (!mounted) return;
      if (e is RetryAfter) _count(e.seconds);
      if (e == ApiError.codeExpired) {
        _count(0);
        code.clear();
      }
      error = e == ApiError.invalidInput && controller.hasTestTools
          ? '개발용 가상 번호를 입력해 주세요.'
          : errorText(e);
      if (e == ApiError.unauthenticated) await controller.handleError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: AppColors.background,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );
  @override
  Widget build(BuildContext context) {
    final current = challenge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kDebugMode &&
            controller.hasTestTools &&
            current == null &&
            !widget.reauthenticate) ...[
          Text(
            '가상 번호만 사용해 주세요. A·B·C는 적격성이 확인된 성인 가상 계정이에요. 신규 가입은 010-0000-0004부터 테스트할 수 있어요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final entry in MockAuthBackend.fixtures.entries)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          phone.text = entry.value;
                          error = null;
                        }),
                  child: Text(
                    '${entry.key} · ${entry.value.substring(entry.value.length - 4)}',
                  ),
                ),
            ],
          ),
        ],
        if (widget.reauthenticate && current == null)
          Text(
            '내 번호 ${controller.profile.value?.profile?.maskedPhone ?? ""}를 입력해 주세요.',
          ),
        if (current == null)
          TextFormField(
            key: const ValueKey('phone-number'),
            enabled: !busy,
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: _field(
              '휴대폰 번호',
            ).copyWith(hintText: '010-0000-0001 또는 +82 10 …'),
            onFieldSubmitted: (_) => _run(),
          )
        else ...[
          Text(
            phone.text.trim(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (kDebugMode && current.testCode != null)
            Text('테스트 인증번호 ${current.testCode}'),
          const SizedBox(height: 12),
          TextFormField(
            key: ValueKey(current.challengeId),
            autofocus: true,
            enabled: !busy,
            controller: code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: _field('인증번호'),
            onFieldSubmitted: (_) => _run(),
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: busy || (remaining > 0 && current == null)
              ? null
              : () => _run(),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size(0, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(current == null ? '인증번호 받기' : '인증하기'),
        ),
        if (current != null)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: busy || remaining > 0
                    ? null
                    : () => _run(resend: true),
                child: Text(
                  remaining > 0 ? '다시 받기 ($remaining초)' : '인증번호 다시 받기',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _count(0);
                        challenge = null;
                        error = null;
                        code.clear();
                      }),
                child: const Text('번호 변경'),
              ),
            ],
          ),
      ],
    );
  }
}
