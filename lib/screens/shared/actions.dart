import 'package:flutter/material.dart';
import '../../services/match_controller.dart';
import '../../services/auth_service.dart';
import '../auth/otp_verify_screen.dart';

Future<bool> perform(
  BuildContext context,
  Future<void> Function() command, {
  String? success,
}) async {
  final controller = MatchController.instance;
  final epoch = controller.generation;
  try {
    await command();
    if (success != null && context.mounted) showMessage(context, success);
    return true;
  } catch (error) {
    if (epoch == controller.generation) await controller.handleError(error);
    if (context.mounted) showMessage(context, errorText(error));
    return false;
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String explanation,
  String action,
) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(explanation),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// 탈퇴는 현재 계정 번호를 다시 인증한 뒤에만 접수합니다.
Future<void> deleteAccount(BuildContext context) async {
  if (!await confirm(
        context,
        '회원 탈퇴',
        '계정 이용을 중단하고 개인정보 삭제 절차를 요청합니다. 본인 번호를 다시 인증해 주세요.',
        '재인증',
      ) ||
      !context.mounted) {
    return;
  }
  final ok = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('탈퇴 전 본인 확인')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: const OtpVerifyScreen(reauthenticate: true),
            ),
          ),
        ),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final ctrl = MatchController.instance;
  await perform(context, () async {
    if (ctrl.active) await ctrl.api.removePushDevice(MatchController.deviceId);
    await ctrl.write<void>('delete', (id) async {
      await ctrl.api.requestAccountDeletion(requestId: id);
    });
    await ctrl.loadProfile();
  });
}

class BusyButton extends StatefulWidget {
  const BusyButton(this.label, this.action, {super.key, this.enabled = true});
  final String label;
  final Future<void> Function() action;
  final bool enabled;
  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy || !widget.enabled
        ? null
        : () async {
            setState(() => busy = true);
            await perform(context, widget.action);
            if (mounted) setState(() => busy = false);
          },
    child: Text(busy ? '처리 중…' : widget.label),
  );
}
