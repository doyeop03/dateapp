import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../main.dart';
import '../../services/auth_service.dart';
import '../../models/user_profile.dart';
import '../../services/match_controller.dart';
import '../../services/mock_auth_backend.dart';
import '../shared/actions.dart';
import 'login_screen.dart';

/// 인증 상태, 가입 여부와 별도 적격성 상태를 확인하고 진입할 화면을 선택합니다.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final controller = MatchController.instance;
  @override
  void initState() {
    super.initState();
    controller.restore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller.startup, controller.profile]),
    builder: (context, _) {
      final init = controller.startup.value;
      if (init.checking) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (init.failed) {
        return Scaffold(
          body: Center(
            child: TextButton(
              onPressed: controller.restore,
              child: const Text('세션을 불러오지 못했어요. 다시 시도'),
            ),
          ),
        );
      }
      final state = controller.profile.value;
      if (state == null) return const LoginScreen();
      if (state.state == AccountState.incomplete) return const _Signup();
      if (controller.active) {
        return MainNavigation(key: ValueKey(state.profile!.id));
      }
      final deleting = state.state == AccountState.deletePending;
      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  deleting ? Icons.hourglass_top : Icons.shield_outlined,
                  size: 46,
                ),
                const SizedBox(height: 16),
                Text(
                  deleting
                      ? '탈퇴 요청이 접수됐어요.'
                      : state.eligibilityState == Eligibility.pending
                      ? '이용 자격 확인을 기다리고 있어요.'
                      : '이용 자격이 확인되지 않았어요.',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (!deleting) const Text('자격 확인이 끝나면 매칭과 채팅을 이용할 수 있어요.'),
                if (!deleting &&
                    kDebugMode &&
                    controller.api is MockMatchService)
                  Wrap(
                    children: [
                      for (final status in [
                        Eligibility.verified,
                        Eligibility.ineligible,
                      ])
                        TextButton(
                          onPressed: () => perform(context, () async {
                            await (controller.api as MockMatchService)
                                .setMockEligibility(status);
                            await controller.loadProfile();
                          }),
                          child: Text(
                            status == Eligibility.verified
                                ? 'Mock 성인 가상 계정 확인'
                                : 'Mock 부적격',
                          ),
                        ),
                    ],
                  ),
                if (!deleting)
                  TextButton(
                    onPressed: () => perform(context, controller.loadProfile),
                    child: const Text('확인 상태 새로고침'),
                  ),
                if (!deleting)
                  TextButton(
                    onPressed: () => deleteAccount(context),
                    child: const Text('회원 탈퇴'),
                  ),
                TextButton(
                  onPressed: () => perform(context, controller.logout),
                  child: const Text('로그아웃'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Signup extends StatefulWidget {
  const _Signup();
  @override
  State<_Signup> createState() => _SignupState();
}

class _SignupState extends State<_Signup> {
  bool terms = false, privacy = false, busy = false;
  String name = '';
  String? error;
  Future<void> submit() async {
    if (busy) return;
    if (!terms || !privacy) {
      setState(() => error = '필수 항목에 동의해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final ctrl = MatchController.instance;
    try {
      await ctrl.write<void>(('signup', name), (id) async {
        await ctrl.api.createMyProfile(
          displayName: name,
          termsVersion: 'mock-v0.2',
          privacyVersion: 'mock-v0.2',
          requestId: id,
        );
      });
      await ctrl.loadProfile();
    } catch (e) {
      if (!mounted) return;
      await ctrl.handleError(e);
      if (mounted) {
        setState(() {
          busy = false;
          error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('회원가입'),
      actions: [
        TextButton(
          onPressed: busy ? null : MatchController.instance.logout,
          child: const Text('로그아웃'),
        ),
      ],
    ),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '전화번호 인증이 끝났어요',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextField(
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: '본인 이름 (선택)',
                  helperText: '내 계정에서만 볼 수 있어요.',
                ),
                maxLength: 50,
                onChanged: (v) => name = v,
              ),
              CheckboxListTile(
                value: terms,
                onChanged: busy
                    ? null
                    : (value) => setState(() => terms = value == true),
                title: const Text('[필수] 서비스 이용약관 동의'),
              ),
              CheckboxListTile(
                value: privacy,
                onChanged: busy
                    ? null
                    : (value) => setState(() => privacy = value == true),
                title: const Text('[필수] 개인정보 처리방침 동의'),
              ),
              const Text('개발용 가상 가입 · 동의 문서 버전 mock-v0.2'),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? '처리 중…' : '가입 완료'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
