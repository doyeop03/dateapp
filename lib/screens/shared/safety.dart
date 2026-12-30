import 'package:flutter/material.dart';
import '../../core/phone_number.dart';
import '../../services/match_controller.dart';
import '../../services/auth_service.dart';
import 'actions.dart';

/// 등록 전 번호 차단은 상대의 가입 여부를 묻지 않고 처리합니다.
Future<void> blockPhone(BuildContext context) async {
  var input = '';
  final number = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('전화번호 차단'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('차단하면 매칭과 연락이 중단돼요. 차단을 해제해도 이전 채팅은 복구되지 않아요.'),
          TextField(
            onChanged: (s) => input = s,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: '차단할 전화번호'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, input),
          child: const Text('차단'),
        ),
      ],
    ),
  );
  if (number == null || !context.mounted) return;
  final c = MatchController.instance;
  await perform(context, () async {
    final phone = normalizePhone(number) ?? (throw ApiError.invalidInput);
    await c.write((
      'blockPhone',
      phone,
    ), (id) => c.api.blockContact(phone, requestId: id));
  }, success: '차단 목록에 추가했어요.');
}

class SafetyMenu extends StatelessWidget {
  const SafetyMenu({
    super.key,
    required this.matchId,
    this.roomId,
    this.allowBlock = true,
    this.messageIds = const [],
  });
  final String matchId;
  final String? roomId;
  final bool allowBlock;
  final List<String> messageIds;

  Future<void> _select(BuildContext context, String choice) async {
    final ctrl = MatchController.instance;
    if (choice == 'report') {
      await showDialog<void>(
        context: context,
        builder: (_) => _ReportDialog(matchId, messageIds),
      );
      return;
    }
    final leave = choice == 'leave';
    final ok = await confirm(
      context,
      leave ? '채팅방에서 나갈까요?' : '상대를 차단할까요?',
      '두 사람의 대화가 종료되고 자동으로 다시 연결되지 않아요. 최초 매칭 기록은 남아요.',
      leave ? '나가기' : '차단',
    );
    if (!ok || !context.mounted) return;
    final done = await perform(context, () async {
      if (leave) {
        await ctrl.write((
          'leave',
          roomId,
        ), (id) => ctrl.api.leaveChatRoom(roomId!, requestId: id));
      } else {
        await ctrl.write((
          'block',
          matchId,
        ), (id) => ctrl.api.blockMatch(matchId, requestId: id));
      }
    }, success: leave ? '채팅방에서 나왔어요.' : '차단했어요.');
    if (done && roomId != null && context.mounted) Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: '안전 및 연락 관리',
    onSelected: (action) => _select(context, action),
    itemBuilder: (_) => [
      if (allowBlock) const PopupMenuItem(value: 'block', child: Text('상대 차단')),
      const PopupMenuItem(value: 'report', child: Text('신고하기')),
      if (roomId != null)
        const PopupMenuItem(value: 'leave', child: Text('채팅방 나가기')),
    ],
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog(this.matchId, this.messageIds);
  final String matchId;
  final List<String> messageIds;
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String? reason;
  String details = '';
  bool evidence = false;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('신고하기'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('신고자 정보는 상대방에게 전달되지 않아요.'),
        DropdownButtonFormField<String>(
          decoration: const InputDecoration(labelText: '신고 사유'),
          onChanged: (s) => setState(() => reason = s),
          items: const [
            DropdownMenuItem(value: 'SPAM', child: Text('스팸')),
            DropdownMenuItem(value: 'HARASSMENT', child: Text('괴롭힘')),
            DropdownMenuItem(value: 'OTHER', child: Text('기타')),
          ],
        ),
        TextField(
          onChanged: (value) => details = value.trim(),
          maxLines: 3,
          decoration: const InputDecoration(labelText: '상세 내용 (선택)'),
        ),
        if (widget.messageIds.isNotEmpty)
          CheckboxListTile(
            value: evidence,
            onChanged: (v) => setState(() => evidence = v == true),
            title: Text('불러온 메시지 ${widget.messageIds.length}건을 증거로 첨부'),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('닫기'),
      ),
      BusyButton('신고 접수', () async {
        final ctrl = MatchController.instance;
        final ids = evidence ? widget.messageIds : const <String>[];
        await ctrl.write(
          ('report', widget.matchId, reason, details, Object.hashAll(ids)),
          (id) => ctrl.api.reportMatch(
            widget.matchId,
            reasonCode: reason!,
            details: details,
            messageIds: ids,
            requestId: id,
          ),
        );
        if (context.mounted) {
          showMessage(context, '신고를 접수했어요.');
          Navigator.pop(context);
        }
      }, enabled: reason != null),
    ],
  );
}
