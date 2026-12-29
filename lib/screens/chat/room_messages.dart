import '../safety.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/message.dart';
import '../../services/local_sig_api.dart';
import 'chat_detail_screen.dart' show messageBubble;

class RoomMessages extends StatefulWidget {
  final LocalSigApi api;
  final String matchId, roomId, partner;
  const RoomMessages({
    super.key,
    required this.api,
    required this.matchId,
    required this.roomId,
    required this.partner,
  });
  @override
  State<RoomMessages> createState() => _RoomMessagesState();
}

class _RoomMessagesState extends State<RoomMessages> {
  final inputFocus = FocusNode();
  final input = TextEditingController();
  final scroll = ScrollController();
  final rows = <Message>[];
  String? cursor, key, error;
  bool busy = false, syncing = false, pending = false;
  late final StreamSubscription<String> subscription;
  String? lastRead;
  bool refreshReceipts = false;

  void acknowledge() {
    if (!mounted || rows.isEmpty || !scroll.hasClients || scroll.offset > 24) {
      return;
    }
    final id = rows.first.id;
    if (lastRead == id || !rows.any((m) => !m.isMe)) return;
    lastRead = id;
    widget.api.markRead(widget.roomId, id).catchError((Object e) {
      if (lastRead == id) lastRead = null;
      if (e is SessionExpired) failed(e);
    });
  }

  void synced() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) acknowledge();
    });
    if (pending && !busy && !syncing) unawaited(receive());
  }

  Future<void> receive() async {
    if (!mounted) return;
    pending = true;
    if (busy || syncing) return;
    syncing = true;
    pending = false;
    try {
      final fresh = <Message>[];
      final existing = rows.map((m) => m.id).toSet();
      // 읽음 이벤트가 오면 이전 페이지에 남아 있는 내 미확인 메시지도 갱신한다.
      final outstanding = <String>{
        if (refreshReceipts)
          for (final m in rows)
            if (m.isMe && !m.readByOther) m.id,
      };
      refreshReceipts = false;
      String? next;
      do {
        final page = await widget.api
            .messages(widget.roomId, widget.partner, cursor: next)
            .timeout(const Duration(seconds: 12));
        if (!mounted) return;
        fresh.addAll(page.items);
        outstanding.removeAll(page.items.map((m) => m.id));
        next = page.cursor;
        if (rows.isEmpty ||
            (outstanding.isEmpty &&
                page.items.any((m) => existing.contains(m.id)))) {
          break;
        }
      } while (next != null);
      if (!mounted) return;
      if (busy) {
        refreshReceipts = true;
        pending = true;
        return;
      }
      if (fresh.isNotEmpty) {
        setState(() {
          if (rows.isEmpty) cursor = next;
          final byId = {for (final m in rows) m.id: m};
          for (final m in fresh) {
            if (byId[m.id]?.readByOther != true) byId[m.id] = m;
          }
          rows
            ..clear()
            ..addAll(byId.values);
          rows.sort((a, b) => int.parse(b.id).compareTo(int.parse(a.id)));
        });
      }
    } catch (e) {
      if (mounted) {
        failed(e);
        if (error != null) setState(() {});
      }
    } finally {
      syncing = false;
      if (mounted) synced();
    }
  }

  @override
  void initState() {
    super.initState();
    widget.api.viewingRoom = widget.roomId;
    scroll.addListener(acknowledge);
    subscription = widget.api.signals.listen((event) {
      if (event == 'expired') {
        failed(SessionExpired());
        return;
      }
      if (event == 'receipt:${widget.roomId}' || event == 'sync') {
        refreshReceipts = true;
      }
      if (event == 'receipt:${widget.roomId}' ||
          event == 'access' ||
          event == 'sync' ||
          event == 'message:${widget.roomId}' ||
          event == 'sent:${widget.roomId}') {
        receive();
      }
    });
    load();
  }

  @override
  void dispose() {
    subscription.cancel();
    widget.api.viewingRoom = null;
    inputFocus.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void closeRoom() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    rows.clear();
    Navigator.popUntil(context, (r) => r == route);
    Navigator.pop(context, true);
  }

  void failed(Object e) {
    if (!mounted) return;
    if (e is SessionExpired || e == '요청 실패 (HTTP 404)') {
      closeRoom();
      return;
    }
    error = e is String ? e : '연결을 확인하고 다시 시도해 주세요.';
  }

  Future<void> load({bool older = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final page = await widget.api
          .messages(
            widget.roomId,
            widget.partner,
            cursor: older ? cursor : null,
          )
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (!older) rows.clear();
      rows.addAll(page.items);
      cursor = page.cursor;
      if (!older && scroll.hasClients) scroll.jumpTo(0);
    } catch (e) {
      failed(e);
    } finally {
      if (mounted) {
        setState(() => busy = false);
        synced();
      }
    }
  }

  Future<void> send() async {
    inputFocus.requestFocus();
    final text = input.text.trim();
    if (busy || text.isEmpty) return;
    if (text.length > 2000) {
      setState(() => error = '메시지는 2,000자 이내로 입력해 주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final random = Random.secure();
    key ??= List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    try {
      final sent = await widget.api
          .sendMessage(widget.roomId, key!, text)
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (!rows.any((m) => m.id == sent.id)) rows.insert(0, sent);
      input.clear();
      key = null;
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (e) {
      failed(e);
    } finally {
      if (mounted) {
        setState(() => busy = false);
        synced();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8F9FE),
    appBar: AppBar(
      title: Text(widget.partner),
      actions: [
        IconButton(
          tooltip: '새 메시지 확인',
          icon: const Icon(Icons.refresh),
          onPressed: busy ? null : () => load(),
        ),
        IconButton(
          tooltip: '채팅방 나가기',
          icon: const Icon(Icons.exit_to_app),
          onPressed: busy
              ? null
              : () async {
                  final ok = await safetyDialog(
                    context,
                    widget.api,
                    'rooms/${widget.roomId}/leave',
                  );
                  if (ok && mounted) closeRoom();
                },
        ),
        SafetyMenu(
          api: widget.api,
          matchId: widget.matchId,
          onBlocked: closeRoom,
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (busy) const LinearProgressIndicator(),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      busy
                          ? '불러오는 중…'
                          : error == null
                          ? '아직 메시지가 없어요.'
                          : '메시지를 새로고침해 주세요.',
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: rows.length + (cursor == null ? 0 : 1),
                    itemBuilder: (_, i) => i == rows.length
                        ? TextButton(
                            onPressed: busy ? null : () => load(older: true),
                            child: const Text('이전 대화 보기'),
                          )
                        : GestureDetector(
                            onLongPress: rows[i].isMe
                                ? null
                                : () => safetyDialog(
                                    context,
                                    widget.api,
                                    'matches/${widget.matchId}/report',
                                    messageId: rows[i].id,
                                  ),
                            child: messageBubble(rows[i]),
                          ),
                  ),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    focusNode: inputFocus,
                    // Enter로 전송해도 Flutter가 편집 종료 시 포커스를 해제하지 않게 한다.
                    onEditingComplete: () {},
                    readOnly: busy,
                    onChanged: (_) => key = null,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      hintText: '메시지를 입력하세요',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(
                  tooltip: '메시지 보내기',
                  onPressed: busy ? null : send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
