import 'package:flutter/material.dart';
import '../../services/local_sig_api.dart';

class PhoneSignupScreen extends StatefulWidget {
  const PhoneSignupScreen({super.key, required this.api});
  final LocalSigApi api;
  @override
  State<PhoneSignupScreen> createState() => _PhoneSignupScreenState();
}

class _PhoneSignupScreenState extends State<PhoneSignupScreen> {
  String name = '';
  bool terms = false, privacy = false, busy = false;
  String? error;

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.signup(name.trim()).timeout(const Duration(seconds: 10));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is String ? e : '가입 결과를 확인하지 못했어요. 뒤로 가서 다시 인증해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid =
        name.trim().isNotEmpty && name.trim().length <= 30 && terms && privacy;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('회원가입')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              '전화번호 인증 완료',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text('5분 안에 가입해 주세요. 기존 테스트 계정이면 입력한 이름으로 변경돼요.'),
            const SizedBox(height: 20),
            TextField(
              enabled: !busy,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: '이름',
                errorText: name.trim().length > 30 ? '이름을 더 짧게 입력해 주세요.' : null,
              ),
              onChanged: (value) => setState(() => name = value),
            ),
            const Text(
              '개발용 모의 약관 · mock-v1\n테스트 정보만 사용해 주세요. 서버에 이름, 전화번호, 동의 시각과 약관 버전이 저장돼요.',
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('[필수] 이용약관 동의'),
              value: terms,
              onChanged: busy ? null : (v) => setState(() => terms = v!),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('[필수] 개인정보 처리방침 동의'),
              value: privacy,
              onChanged: busy ? null : (v) => setState(() => privacy = v!),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: valid && !busy ? submit : null,
              child: Text(busy ? '가입 중…' : '가입 완료'),
            ),
          ],
        ),
      ),
    );
  }
}
