import '../safety.dart';
import 'dart:async';
import '../../main.dart';
import '../home/home_screen.dart';
import '../my/my_screen.dart';
import '../chat/chat_screen.dart';
import 'friend_screen.dart';
import 'dart:math';
import '../register/server_contact_dialog.dart';
import 'package:flutter/material.dart';
import '../../models/waiting_user.dart';
import '../../services/local_sig_api.dart';
import 'widgets/waiting_user_list_card.dart';

class ServerRegistrationsScreen extends StatefulWidget {
  final LocalSigApi api;
  final String phone;
  const ServerRegistrationsScreen({
    super.key,
    required this.api,
    required this.phone,
  });
  @override
  State<ServerRegistrationsScreen> createState() =>
      _ServerRegistrationsScreenState();
}

class _ServerRegistrationsScreenState extends State<ServerRegistrationsScreen> {
  List<RoomSummary> summaries = [];
  Map<String, int> get unread => {
    for (final room in summaries) room.id: room.unread,
  };
  int noticeCount = 0, noticeVersion = 0;
  Future<void> updateNotices() async {
    final version = ++noticeVersion;
    try {
      final result = await widget.api.notices(limit: 1);
      if (mounted && version == noticeVersion) {
        setState(() => noticeCount = result.unread);
      }
    } catch (_) {
      // 연결 복구 시 sync에서 다시 받는다.
    }
  }

  int revision = 0;
  late final StreamSubscription<String> subscription;
  @override
  void initState() {
    super.initState();
    subscription = widget.api.signals.listen(onSignal);
    unawaited(widget.api.listenForChat());
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  Future<void> onSignal(String signal) async {
    if (!mounted || leaving) return;
    if (signal == 'expired') {
      if (widget.api.viewingRoom == null &&
          ModalRoute.of(context)?.isCurrent == true) {
        refresh();
      }
      return;
    }
    if (signal.startsWith('receipt:')) return;
    if (!signal.startsWith('read:')) unawaited(updateNotices());
    if (signal == 'notices') return;
    if (signal == 'access') refresh();
    if (signal == 'match' || signal == 'room') {
      if (ModalRoute.of(context)?.isCurrent == true) refresh();
      return;
    }
    final version = ++revision;
    try {
      final next = await widget.api.rooms();
      if (!mounted || version != revision || leaving) return;
      setState(() => summaries = next);
      if (signal.startsWith('message:')) {
        final room = signal.substring(8);
        if (widget.api.viewingRoom != room && (unread[room] ?? 0) > 0) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('새 메시지가 도착했어요.'),
                duration: Duration(seconds: 2),
              ),
            );
        }
        if (!cards.any((c) => c.roomId == room) &&
            widget.api.viewingRoom == null) {
          refresh();
        }
      }
    } on SessionExpired {
      if (mounted &&
          widget.api.viewingRoom == null &&
          ModalRoute.of(context)?.isCurrent == true) {
        refresh();
      }
    } catch (_) {
      // 일시적 장애 시 마지막으로 확인한 숫자를 유지한다.
    }
  }

  AccountProfile? profile;
  int profileVersion = 0;
  Future<void> rename(String value) async {
    final updated = await widget.api.rename(value);
    if (!mounted) return;
    profileVersion++;
    setState(() => profile = updated);
  }

  List<SignalCard> cards = [];
  late Future<List<WaitingUser>> users = load();
  Future<List<WaitingUser>> load() async {
    try {
      final version = profileVersion;
      final result = await widget.api.profile();
      if (version == profileVersion) profile = result;
      final rows = await widget.api.registrations().timeout(
        const Duration(seconds: 15),
      );
      cards = await widget.api.matchCards().timeout(
        const Duration(seconds: 10),
      );
      final ticket = ++revision;
      final next = await widget.api.rooms();
      if (ticket == revision) summaries = next;
      return rows;
    } on SessionExpired {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('로그인이 만료됐어요. 다시 인증해 주세요.')),
        );
        Navigator.pop(context);
      }
      return [];
    }
  }

  Future<void> addContact() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ServerContactDialog(api: widget.api),
    );
    if (!mounted || result == null) return;
    if (!result) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('로그인이 만료됐어요. 다시 인증해 주세요.')));
      Navigator.pop(context);
      return;
    }
    setState(() {
      users = load();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('연락처를 등록했어요.')));
  }

  final pending = <String, String>{};
  bool cancelling = false;

  Future<void> cancelContact(WaitingUser user) async {
    if (!user.canCancel || cancelling || leaving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('등록을 취소할까요?'),
        content: Text('${user.name} (${user.phone})을 내 등록 목록에서 제외해요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('유지'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('취소 확정'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => cancelling = true);
    final key = '${user.id}/${user.registeredAt.toIso8601String()}';
    final requestId = pending.putIfAbsent(key, () {
      final random = Random.secure();
      return 'cancel-${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
    });
    try {
      await widget.api
          .cancelRegistration(user.id, requestId)
          .timeout(const Duration(seconds: 15));
      pending.remove(key);
      if (!mounted) return;
      setState(() {
        users = load();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('등록을 취소했어요.')));
    } on SessionExpired {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('다시 로그인해 주세요.')));
        Navigator.pop(context);
      }
    } on RegistrationLocked {
      pending.remove(key);
      if (mounted) {
        refresh();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('매칭이 성립해 등록을 취소할 수 없어요.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is String ? e : '취소 결과를 확인하지 못했어요. 새로고침 후 다시 시도해 주세요.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => cancelling = false);
    }
  }

  bool leaving = false;
  Future<void> logout() async {
    if (leaving) return;
    leaving = true;
    try {
      await widget.api.logout();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      leaving = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('키체인 삭제 실패 · 로그아웃을 다시 시도해 주세요.')),
        );
      }
    }
  }

  bool revealing = false;
  Future<void> reveal(SignalCard card) async {
    if (revealing || leaving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('매칭 상대를 확인할까요?'),
        content: const Text('내가 저장한 이름과 매칭 날짜가 나에게만 보여요. 확인하면 내 대기 목록에서 빠져요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('나중에'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('확인하기'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => revealing = true);
    try {
      await widget.api
          .revealMatch(card.id)
          .timeout(const Duration(seconds: 15));
      if (mounted) refresh();
    } on SessionExpired {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('다시 로그인해 주세요.')));
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공개 결과를 확인하지 못했어요. 새로고침해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => revealing = false);
    }
  }

  Widget matchTile(SignalCard card) {
    final hidden = card.state == 'HIDDEN';
    final shown = card.state == 'REVEALED';
    final date = card.matchedAt;
    return Card(
      child: ListTile(
        leading: Icon(
          hidden
              ? Icons.favorite_outline
              : shown
              ? Icons.favorite
              : Icons.lock_outline,
          color: FriendColors.primary,
        ),
        title: Text(
          hidden
              ? '새로운 시그널이 도착했어요.'
              : shown
              ? card.label!
              : '연락이 제한된 매칭',
        ),
        subtitle: Text(
          hidden
              ? '눌러서 상대 확인'
              : shown
              ? '${date!.year}년 ${date.month}월 ${date.day}일 매칭 · ${card.roomId == null ? '채팅 잠김' : '채팅방 열림'}'
              : '연락을 시작할 수 없어요.',
        ),
        trailing: SafetyMenu(
          api: widget.api,
          matchId: card.id,
          onBlocked: refresh,
          restricted: !hidden && !shown,
        ),
        onTap: hidden ? () => reveal(card) : null,
      ),
    );
  }

  void refresh() => setState(() {
    users = load();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<WaitingUser>>(
    future: users,
    builder: (context, snapshot) {
      final data = snapshot.data ?? [];
      final error = snapshot.error;
      final loading =
          revealing ||
          cancelling ||
          snapshot.connectionState != ConnectionState.done;
      final status = loading
          ? const Center(child: CircularProgressIndicator())
          : error == null
          ? null
          : Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(error is String ? error : '서버 연결을 확인해 주세요.'),
                  TextButton(onPressed: refresh, child: const Text('다시 시도')),
                  TextButton(onPressed: logout, child: const Text('로그아웃')),
                ],
              ),
            );
      final activeCount = cards.where((c) => c.state != 'RESTRICTED').length;
      return MainNavigation(
        api: widget.api,
        noticeCount: noticeCount,
        onNoticeReturn: () {
          updateNotices();
          refresh();
        },
        unread: unread.values.fold<int>(0, (sum, n) => sum + n),
        serverPages: [
          status ??
              HomeScreen(
                registered: data,
                matches: activeCount,
                refresh: refresh,
              ),
          status ??
              Container(
                color: FriendColors.background,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const FriendSectionTitle('매칭'),
                        IconButton(
                          onPressed: refresh,
                          tooltip: '새로고침',
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    if (cards.isEmpty) const Text('아직 매칭이 없어요.'),
                    for (final card in cards) matchTile(card),
                    const SizedBox(height: 16),
                    PrimaryFriendButton(text: '연락처 등록', onPressed: addContact),
                    const SizedBox(height: 20),
                    const FriendSectionTitle('등록한 친구'),
                    const SizedBox(height: 12),
                    if (data.isEmpty)
                      const Text('등록한 번호가 없어요.')
                    else
                      WaitingUserListCard(users: data, onCancel: cancelContact),
                  ],
                ),
              ),
          status ??
              ChatPage(
                guest: false,
                api: widget.api,
                refresh: refresh,
                rooms: summaries,
              ),
          status ??
              MyPage(
                api: widget.api,
                account: (
                  name: profile!.name,
                  phone: profile!.maskedPhone,
                  dateLabel: profile!.dateLabel,
                  rename: rename,
                  refresh: refresh,
                  count: data.length,
                  matches: activeCount,
                  logout: logout,
                ),
              ),
        ],
      );
    },
  );
}
