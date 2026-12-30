import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../models/message.dart';
import '../../models/match_snapshot.dart';
import '../../services/auth_service.dart';
import '../../services/match_controller.dart';
import '../shared/actions.dart';
import '../shared/safety.dart';

class ChatDetailScreen extends StatefulWidget {
  const ChatDetailScreen({super.key, required this.roomId});
  final String roomId;
  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final ctrl = MatchController.instance;
  final _messageController = TextEditingController();
  final scroll = ScrollController();
  late final int epoch;
  StreamSubscription<StateHint>? subscription;
  List<Message> messages = [];
  String? next, error, lastRead;
  bool loading = true, sending = false;
  int _version = 0;
  bool get alive => mounted && epoch == ctrl.generation;
  @override
  void initState() {
    super.initState();
    epoch = ctrl.generation;
    ctrl.snapshot.addListener(_sync);
    scroll.addListener(_readOnReturn);
    subscription = ctrl.api
        .onRoomStateChanged(widget.roomId)
        .listen((_) => _sync(), onError: (_) => _sync());
    _load();
  }

  @override
  void dispose() {
    ctrl.snapshot.removeListener(_sync);
    subscription?.cancel();
    scroll.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _readOnReturn() {
    if (alive &&
        scroll.hasClients &&
        scroll.offset <= 8 &&
        !loading &&
        messages.isNotEmpty &&
        messages.first.id != lastRead) {
      _sync();
    }
  }

  void _sync() {
    if (!mounted) return;
    if (!alive ||
        !ctrl.snapshot.value.rooms.any((room) => room.id == widget.roomId)) {
      _version++;
      subscription?.cancel();
      setState(() {
        messages = [];
        loading = false;
        _messageController.clear();
      });
      return;
    }
    unawaited(_load());
  }

  /// 최신 페이지와 기존에 열어 본 범위의 읽음 상태를 동기화합니다.
  Future<void> _load({bool older = false}) async {
    if (!alive) return;
    final current = ++_version;
    if (older) setState(() => loading = true);
    try {
      var cursor = older ? next : null;
      final items = older ? List<Message>.of(messages) : <Message>[];
      final oldest = messages.lastOrNull?.id;
      do {
        final page = await ctrl.api.listMessages(widget.roomId, cursor: cursor);
        if (!alive || current != _version) return;
        items.addAll(page.items);
        cursor = page.nextCursor;
      } while (!older &&
          cursor != null &&
          oldest != null &&
          !items.any((item) => item.id == oldest));
      if (!alive || current != _version) return;
      setState(() {
        next = cursor;
        error = null;
        messages = items;
        loading = false;
      });
      if (mounted &&
          items.isNotEmpty &&
          items.first.id != lastRead &&
          ModalRoute.of(context)?.isCurrent == true &&
          (!scroll.hasClients || scroll.offset <= 8) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await ctrl.api.markRoomRead(
          widget.roomId,
          throughMessageId: items.first.id,
        );
        if (alive && current == _version) lastRead = items.first.id;
      }
    } catch (e) {
      if (!alive || current != _version) return;
      setState(() {
        error = errorText(e);
        loading = false;
        if (e == ApiError.chatUnavailable || e == ApiError.notFound) {
          messages = [];
        }
      });
      await ctrl.handleError(e);
    }
  }

  Future<void> _sendMessage() async {
    if (!alive ||
        error != null ||
        !ctrl.snapshot.value.rooms.any((r) => r.id == widget.roomId)) {
      return;
    }
    final content = _messageController.text.trim();
    if (content.isEmpty || sending) return;
    setState(() => sending = true);
    final success = await perform(context, () async {
      await ctrl.write<void>(('message', widget.roomId, content), (id) async {
        await ctrl.api.sendMessage(
          widget.roomId,
          clientMessageId: id,
          content: content,
        );
      });
    });
    if (!alive) return;
    if (success) {
      _messageController.clear();
      if (scroll.hasClients) scroll.jumpTo(0);
    }
    setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final room = ctrl.snapshot.value.rooms
        .where((r) => r.id == widget.roomId)
        .firstOrNull;
    if (!alive || room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('채팅')),
        body: const Center(child: Text('이 채팅방은 더 이상 이용할 수 없어요.')),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(room.targetName, overflow: TextOverflow.ellipsis),
        actions: [
          SafetyMenu(
            key: ValueKey(room.id),
            matchId: room.matchId,
            roomId: room.id,
            messageIds: messages.map((msg) => msg.id).toList(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (loading) const LinearProgressIndicator(),
            if (error != null)
              TextButton(onPressed: _load, child: Text('$error 다시 시도')),
            Expanded(
              child: messages.isEmpty
                  ? Center(child: Text(loading ? '' : '첫 메시지를 보내 보세요.'))
                  : ListView.builder(
                      controller: scroll,
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length + (next == null ? 0 : 1),
                      itemBuilder: (context, index) {
                        if (index == messages.length) {
                          return TextButton(
                            onPressed: loading
                                ? null
                                : () => _load(older: true),
                            child: const Text('이전 메시지 보기'),
                          );
                        }
                        return _buildMessageBubble(messages[index]);
                      },
                    ),
            ),
            Material(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        enabled: !sending && error == null,
                        controller: _messageController,
                        textInputAction: TextInputAction.send,
                        maxLength: 2000,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: '메시지를 입력하세요...',
                          counterText: '',
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: sending || error != null ? null : _sendMessage,
                      tooltip: '보내기',
                      icon: const Icon(Icons.send, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Message message) {
    final isMe = message.isMe;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary.withAlpha(40),
              child: Text(
                '상',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],

          if (isMe) ...[
            Text(
              message.readByOther
                  ? '읽음  ${message.formattedTime}'
                  : message.formattedTime,
              style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF)),
            ),
            const SizedBox(width: 6),
          ],

          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isMe ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 18),
                ),
                boxShadow: isMe
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withAlpha(5),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
              child: Text(
                message.content,
                style: TextStyle(
                  fontSize: 14,
                  color: isMe ? Colors.white : const Color(0xFF1F2937),
                  height: 1.3,
                ),
              ),
            ),
          ),

          if (!isMe) ...[
            const SizedBox(width: 6),
            Text(
              message.formattedTime,
              style: const TextStyle(fontSize: 10, color: Color(0xFF9CA3AF)),
            ),
          ],
        ],
      ),
    );
  }
}
