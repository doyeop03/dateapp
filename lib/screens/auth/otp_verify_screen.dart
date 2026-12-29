import 'phone_signup_screen.dart';
import 'package:flutter/material.dart';
import '../../services/local_sig_api.dart';
import '../friend/server_registrations_screen.dart';

class OtpVerifyScreen extends StatefulWidget {
  const OtpVerifyScreen({super.key, this.client});
  final LocalSigApi? client;
  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  late final api = widget.client ?? LocalSigApi();
  final phone = TextEditingController();
  final code = TextEditingController();
  String? challengeId;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    api.close();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final number = phone.text.replaceAll('-', '').trim();
    final id = challengeId;
    if (!RegExp(r'^0100000000[123]$').hasMatch(number)) {
      setState(() => error = '테스트 번호 01000000001~01000000003만 사용할 수 있어요.');
      return;
    }
    if (id != null && !RegExp(r'^\d{6}$').hasMatch(code.text)) {
      setState(() => error = '인증번호 6자리를 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      const timeout = Duration(seconds: 10);
      if (id == null) {
        challengeId = await api.requestCode(number).timeout(timeout);
        return;
      }
      final signedIn = await api.verify(id, code.text).timeout(timeout);
      if (!mounted) return;
      challengeId = null;
      code.clear();
      if (!signedIn) {
        final joined = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => PhoneSignupScreen(api: api)),
        );
        if (!mounted || joined != true) return;
      }
      try {
        await api.saveSession();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('키체인 저장 실패 · 이번 실행에서만 로그인돼요.')),
        );
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ServerRegistrationsScreen(api: api, phone: number),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      error = e is String ? e : 'mock 서버 연결을 확인해 주세요.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('전화번호 로그인')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('개발용 계정 01000000003 · 실제 문자는 발송되지 않아요.'),
        const SizedBox(height: 20),
        TextField(
          controller: phone,
          enabled: !busy && challengeId == null,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: '전화번호'),
        ),
        if (challengeId != null)
          TextField(
            controller: code,
            enabled: !busy,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: '인증번호',
              helperText: '테스트 인증번호 123456',
            ),
          ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: busy ? null : submit,
          child: Text(
            busy
                ? '처리 중…'
                : challengeId == null
                ? '인증번호 요청'
                : '로그인',
          ),
        ),
        if (challengeId != null)
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    challengeId = null;
                    error = null;
                    code.clear();
                  }),
            child: const Text('번호 변경 / 다시 요청'),
          ),
      ],
    ),
  );
}
