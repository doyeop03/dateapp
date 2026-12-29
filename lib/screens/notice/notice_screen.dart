import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/notification_item.dart';
import '../../services/local_sig_api.dart';

class NoticePage extends StatefulWidget {
  final LocalSigApi? api;
  const NoticePage({super.key, this.api});
  @override
  State<NoticePage> createState() => _NoticePageState();
}

class _NoticePageState extends State<NoticePage> {
  final items = <Notice>[];
  String? cursor, error;
  bool unreadOnly = false, loading = false, opening = false;
  int revision = 0;
  StreamSubscription<String>? subscription;

  @override
  void initState() {
    super.initState();
    subscription = widget.api?.signals.listen((signal) {
      if (!opening &&
          (signal == 'sync' ||
              signal == 'match' ||
              signal == 'room' ||
              signal == 'notices' ||
              signal.startsWith('message:'))) {
        load();
      }
    });
    load();
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Future<void> load({bool more = false}) async {
    final api = widget.api;
    if (api == null) return;
    final version = ++revision;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final page = await api.notices(
        cursor: more ? cursor : null,
        unreadOnly: unreadOnly,
      );
      if (!mounted || version != revision) return;
      if (!more) items.clear();
      items.addAll(page.items);
      cursor = page.cursor;
    } on SessionExpired {
      if (mounted) Navigator.pop(context);
    } catch (_) {
      error = '알림을 불러오지 못했어요.';
    } finally {
      if (mounted && version == revision) setState(() => loading = false);
    }
  }

  Future<void> open(Notice notice) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      if (!notice.read) await widget.api!.readNotice(notice.id);
      if (mounted) Navigator.pop(context, notice);
    } on SessionExpired {
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          opening = false;
          error = '읽음 처리에 실패했어요. 다시 눌러 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8F9FE),
    appBar: AppBar(
      title: const Text('알림'),
      actions: [
        if (widget.api != null)
          IconButton(
            tooltip: '알림 새로고침',
            onPressed: loading ? null : () => load(),
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.api != null)
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              label: const Text('안 읽은 알림만'),
              selected: unreadOnly,
              onSelected: (v) {
                unreadOnly = v;
                items.clear();
                cursor = null;
                load();
              },
            ),
          ),
        if (loading || opening) const LinearProgressIndicator(),
        if (error != null) Text(error!),
        if (!loading && items.isEmpty && error == null)
          const Center(child: Text('새 알림이 없어요.')),
        for (final n in items)
          Card(
            child: ListTile(
              onTap: () => open(n),
              leading: Badge(
                isLabelVisible: !n.read,
                child: Icon(switch (n.type) {
                  'MATCH_CREATED' => Icons.favorite,
                  'CHAT_READY' => Icons.forum,
                  _ => Icons.chat_bubble_outline,
                }),
              ),
              title: Text(
                n.title,
                style: TextStyle(
                  fontWeight: n.read ? FontWeight.normal : FontWeight.bold,
                ),
              ),
              subtitle: Text(n.body),
              trailing: Text(
                '${n.createdAt.month}/${n.createdAt.day} ${TimeOfDay.fromDateTime(n.createdAt).format(context)}',
              ),
            ),
          ),
        if (cursor != null)
          TextButton(
            onPressed: loading ? null : () => load(more: true),
            child: const Text('이전 알림 보기'),
          ),
      ],
    ),
  );
}
