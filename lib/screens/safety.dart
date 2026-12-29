import 'dart:math';
import 'package:flutter/material.dart';
import '../services/local_sig_api.dart';

class SafetyMenu extends StatelessWidget {
  final LocalSigApi api;
  final String matchId;
  final VoidCallback onBlocked;
  final bool restricted;
  const SafetyMenu({
    super.key,
    required this.api,
    required this.matchId,
    required this.onBlocked,
    this.restricted = false,
  });
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: '차단 및 신고',
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'report', child: Text('신고하기')),
      if (!restricted) const PopupMenuItem(value: 'block', child: Text('차단하기')),
    ],
    onSelected: (action) async {
      final ok = await safetyDialog(context, api, 'matches/$matchId/$action');
      if (ok && action == 'block' && context.mounted) onBlocked();
    },
  );
}

Future<bool> safetyDialog(
  BuildContext context,
  LocalSigApi api,
  String path, {
  String? messageId,
}) async {
  final leave = path.endsWith("/leave"),
      report = path.endsWith('/report'),
      undo = path.endsWith('/unblock'),
      phone = path == 'blocks';
  final title = leave
      ? '채팅방 나가기'
      : report
      ? '신고'
      : undo
      ? '차단 해제'
      : '차단';
  String reason = 'SPAM', value = '';
  String? error, key;
  bool busy = false;
  final random = Random.secure();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => StatefulBuilder(
      builder: (ctx, update) {
        Future<void> submit() async {
          if (busy) return;
          update(() {
            busy = true;
            error = null;
          });
          key ??= List.generate(
            16,
            (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
          ).join();
          try {
            await api
                .safetyAction(path, {
                  'requestId': key!,
                  if (phone) 'phone': value.trim(),
                  if (report) 'reasonCode': reason,
                  if (report && value.trim().isNotEmpty)
                    'details': value.trim(),
                  if (messageId != null) 'messageIds': [int.parse(messageId)],
                })
                .timeout(const Duration(seconds: 12));
            if (dialog.mounted && ModalRoute.of(dialog)?.isCurrent == true) {
              Navigator.pop(dialog, true);
            }
          } catch (e) {
            if (ctx.mounted) {
              update(() {
                busy = false;
                error = e is SessionExpired
                    ? '다시 로그인해 주세요.'
                    : phone && e == '요청 실패 (HTTP 400)'
                    ? '본인 번호가 아닌 010 번호를 입력해 주세요.'
                    : '요청을 완료하지 못했어요. 다시 시도해 주세요.';
              });
            }
          }
        }

        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  leave
                      ? '나가면 두 사람 모두 이 대화를 다시 열거나 메시지를 보낼 수 없어요. 상대는 차단 목록에 추가되지 않아요.'
                      : report
                      ? messageId == null
                            ? '신고해도 자동으로 차단되지 않아요.'
                            : '선택한 메시지 1건을 신고에 첨부해요.'
                      : undo
                      ? '해제해도 기존 매칭과 대화는 복구되지 않아요.'
                      : '서로 대화할 수 없게 돼요. 차단을 해제해도 기존 매칭과 대화는 복구되지 않아요.',
                ),
                if (report)
                  DropdownButton<String>(
                    value: reason,
                    isExpanded: true,
                    items: [
                      for (final entry in const {
                        'SPAM': '스팸',
                        'HARASSMENT': '괴롭힘',
                        'IMPERSONATION': '사칭',
                        'OTHER': '기타',
                      }.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (v) => update(() {
                            reason = v!;
                            key = null;
                          }),
                  ),
                if (report || phone)
                  TextField(
                    enabled: !busy,
                    maxLength: phone ? 40 : 1000,
                    maxLines: phone ? 1 : 3,
                    keyboardType: phone
                        ? TextInputType.phone
                        : TextInputType.multiline,
                    decoration: InputDecoration(
                      labelText: phone ? '전화번호' : '상세 내용 (선택)',
                    ),
                    onChanged: (v) {
                      value = v;
                      key = null;
                    },
                  ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialog, false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? '처리 중…' : title),
            ),
          ],
        );
      },
    ),
  );
  if (result == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          leave
              ? '채팅방에서 나왔어요.'
              : report
              ? '신고를 접수했어요.'
              : undo
              ? '차단을 해제했어요.'
              : '차단했어요.',
        ),
      ),
    );
  }
  return result == true;
}

class BlockList extends StatefulWidget {
  final LocalSigApi api;
  const BlockList(this.api, {super.key});
  @override
  State<BlockList> createState() => _BlockListState();
}

class _BlockListState extends State<BlockList> {
  late var list = widget.api.blocks();
  void reload() => setState(() => list = widget.api.blocks());
  Future<void> change(String path) async {
    if (await safetyDialog(context, widget.api, path) && mounted) reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('차단 관리')),
    body: SafeArea(
      child: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.block),
            title: const Text('전화번호로 차단'),
            onTap: () => change('blocks'),
          ),
          FutureBuilder(
            future: list,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (s.hasError) {
                return TextButton(
                  onPressed: reload,
                  child: const Text('목록 다시 불러오기'),
                );
              }
              if (s.data!.isEmpty) {
                return const Center(child: Text('차단한 사람이 없어요.'));
              }
              return Column(
                children: [
                  for (final b in s.data!)
                    ListTile(
                      title: Text(b.label),
                      trailing: TextButton(
                        onPressed: () => change('blocks/${b.id}/unblock'),
                        child: const Text('해제'),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
