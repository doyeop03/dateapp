import 'package:flutter/material.dart';

import '../../core/phone_number.dart';
import '../../services/match_controller.dart';
import '../../services/match_service.dart';
import '../friend/match_feedback.dart';

class ManualRegistrationDialog extends StatefulWidget {
  const ManualRegistrationDialog({super.key});

  @override
  State<ManualRegistrationDialog> createState() =>
      _ManualRegistrationDialogState();
}

class _ManualRegistrationDialogState extends State<ManualRegistrationDialog> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _label = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    String feedback;
    try {
      final results = await MatchController.instance.register([
        RegistrationInput(_phone.text, label: _label.text),
      ]);
      final outcome = results.single;
      if (!mounted) return;
      if (outcome == RegistrationOutcome.registered) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(registrationMessage(outcome))));
        Navigator.pop(context, true);
        return;
      }
      feedback = registrationMessage(outcome);
    } catch (error) {
      feedback = matchErrorMessage(error);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = feedback;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: const Text('전화번호 직접 입력'),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('가상 번호만 입력해 주세요. 예: 010-0000-0002'),
              TextFormField(
                controller: _phone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: '휴대폰 번호',
                  hintText: '010-0000-0002 또는 +82 …',
                ),
                validator: (value) => normalizePhone(value ?? '') == null
                    ? '올바른 휴대폰 번호를 입력해 주세요.'
                    : null,
              ),
              TextFormField(
                controller: _label,
                enabled: !_saving,
                maxLength: 50,
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? '내가 볼 이름을 입력해 주세요.' : null,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: '내 연락처 별칭 (필수)'),
              ),
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: Text(_saving ? '등록 중…' : '등록 확인'),
          ),
        ],
      ),
    );
  }
}
