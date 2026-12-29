import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/local_sig_api.dart';

class ServerContactDialog extends StatefulWidget {
  final LocalSigApi api;
  const ServerContactDialog({super.key, required this.api});
  @override
  State<ServerContactDialog> createState() => _ServerContactDialogState();
}

class _ServerContactDialogState extends State<ServerContactDialog> {
  String label = '', phone = '';
  String? error, requestId;
  bool busy = false;
  void edit(VoidCallback update) => setState(() {
    update();
    requestId = null;
    error = null;
  });

  Future<void> submit() async {
    if (busy) return;
    final number = phone.replaceAll(RegExp(r'[\s-]'), '');
    if (label.trim().isEmpty || label.trim().length > 50) {
      setState(() => error = '이름을 1~50자로 입력해 주세요.');
      return;
    }
    if (!RegExp(r'^(010|\+8210)\d{8}$').hasMatch(number)) {
      setState(() => error = '010으로 시작하는 휴대폰 번호를 확인해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    // 응답을 못 받은 경우 입력이 그대로라면 같은 요청으로 재시도한다.
    final random = Random.secure();
    requestId ??= List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    try {
      final outcome = await widget.api
          .registerContact(requestId!, label.trim(), number)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (outcome == 'ACCEPTED') {
        Navigator.pop(context, true);
        return;
      }
      requestId = null;
      error = switch (outcome) {
        'SELF_REGISTRATION' => '본인 번호는 등록할 수 없어요.',
        'DUPLICATE' => '이미 등록한 번호예요.',
        'INVALID_PHONE' => '전화번호를 확인해 주세요.',
        _ => '등록 결과를 확인하지 못했어요.',
      };
    } on SessionExpired {
      if (mounted) Navigator.pop(context, false);
    } catch (e) {
      error = e is String ? e : '응답을 받지 못했어요. 같은 내용으로 다시 시도해 주세요.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('연락처 등록'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('개발용 서버에 저장돼요. 테스트 번호를 사용해 주세요.'),
            TextField(
              enabled: !busy,
              autofocus: true,
              maxLength: 50,
              decoration: const InputDecoration(labelText: '표시 이름'),
              onChanged: (v) => edit(() => label = v),
            ),
            TextField(
              enabled: !busy,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: '전화번호',
                hintText: '010-0000-0003',
              ),
              onChanged: (v) => edit(() => phone = v),
              onSubmitted: (_) => submit(),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: busy ? null : submit,
          child: Text(busy ? '등록 중…' : '등록'),
        ),
      ],
    ),
  );
}
