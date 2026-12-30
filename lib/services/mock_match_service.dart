part of 'mock_auth_backend.dart';

class _Registration {
  _Registration(this.id, this.owner, this.phone, this.label, this.createdAt);
  final String id, owner, phone, label;
  final DateTime createdAt;
  bool cancelled = false;
  _Signal? signal;
  bool get waiting =>
      !cancelled && !(signal?.revealed.contains(owner) ?? false);
}

class _Signal {
  _Signal(this.id, this.createdAt, this.sides);
  final String id;
  final DateTime createdAt;
  final Map<String, _Registration> sides;
  final revealed = <String>{};
  final readIndex = <String, int>{};
  final messages =
      <({String id, String author, String content, DateTime time})>[];
  String? room;
  bool restricted = false;
  String other(String owner) => sides.keys.firstWhere((id) => id != owner);
  bool get open => room != null && !restricted;
}

class _Notice {
  _Notice(this.id, this.type, this.matchId, this.roomId, this.createdAt);
  final String id, matchId;
  final String? roomId;
  final NoticeType type;
  final DateTime createdAt;
  bool read = false;
  NotificationItem get item {
    final (title, body) = switch (type) {
      NoticeType.matchCreated => ('새로운 시그널', '새로운 시그널이 도착했어요.'),
      NoticeType.chatReady => ('채팅 준비 완료', '이제 대화를 시작할 수 있어요.'),
      NoticeType.newMessage => ('새 메시지', '새로운 메시지가 도착했어요.'),
    };
    return NotificationItem(
      id: id,
      type: type,
      title: title,
      body: body,
      matchId: matchId,
      roomId: roomId,
      createdAt: createdAt,
      isRead: read,
    );
  }
}

/// 전화번호는 가상 서버 내부에만 두고 각 계정의 조회 권한에 맞는 DTO를 만듭니다.
class MockMatchService extends MockAuthBackend implements SigBackend {
  MockMatchService({super.latency, super.storage, super.clock});
  final _entries = <(String, String), _Registration>{};
  final _signals = <(String, String), _Signal>{};
  final _notifications = <String, List<_Notice>>{};
  final _blocks = <(String, String), BlockItem>{};
  final _reports =
      <
        String,
        ({
          String author,
          String matchId,
          String reason,
          String? details,
          List<String> evidence,
        })
      >{};
  final _events =
      StreamController<({String owner, StateHint hint})>.broadcast();
  final _roomEvents =
      StreamController<({String owner, StateHint hint})>.broadcast();
  final _pushAttempts = <({String deviceId, String body})>[];
  bool background = false;
  @visibleForTesting
  List<({String deviceId, String body})> get pushAttempts =>
      List.unmodifiable(_pushAttempts);

  (String, String) _pair(String a, String b) =>
      a.compareTo(b) < 0 ? (a, b) : (b, a);
  bool _blocked(_Account a, _Account b) =>
      _blocks.containsKey((a.id, b.phone)) ||
      _blocks.containsKey((b.id, a.phone));
  _Account _byId(String id) => _accounts.values.firstWhere(
    (a) => a.id == id,
    orElse: () => throw ApiError.notFound,
  );
  void _hint(String owner, String type, [String? resourceId]) {
    final hint = (eventId: _id(), type: type, resourceId: resourceId);
    _events.add((owner: owner, hint: hint));
    if (resourceId != null &&
        ['MESSAGE_CREATED', 'READ_UPDATED', 'ROOM_CLOSED'].contains(type)) {
      _roomEvents.add((owner: owner, hint: hint));
    }
  }

  @override
  Stream<StateHint> onMyStateChanged() {
    final owner = _active.id;
    final generation = _generation;
    return _events.stream
        .where(
          (e) =>
              e.owner == owner &&
              generation == _generation &&
              _current?.active == true &&
              now.isBefore(_expires!),
        )
        .map((e) => e.hint);
  }

  @override
  Stream<StateHint> onRoomStateChanged(String roomId) {
    final owner = _active;
    final epoch = _generation;
    final room = _room(owner, roomId);
    // listen 직후의 이벤트도 놓치지 않도록 브로드캐스트 스트림에 바로 연결합니다.
    return _roomEvents.stream
        .where(
          (event) =>
              epoch == _generation &&
              _current?.id == owner.id &&
              owner.active &&
              now.isBefore(_expires!) &&
              event.owner == owner.id &&
              event.hint.resourceId == roomId,
        )
        .map(
          (event) => room.open
              ? event.hint
              : (
                  eventId: event.hint.eventId,
                  type: 'ROOM_CLOSED',
                  resourceId: roomId,
                ),
        );
  }

  /// 앱 내 알림을 먼저 기록한 뒤 허용한 기기에만 일반 문구를 전달합니다.
  void _notify(String owner, _Signal signal, NoticeType type) {
    final notice = _Notice(
      _id(),
      type,
      signal.id,
      type == NoticeType.matchCreated ? null : signal.room,
      now,
    );
    (_notifications[owner] ??= []).insert(0, notice);
    _hint(owner, 'NOTIFICATION_CREATED', notice.id);
    final account = _byId(owner);
    if ((type == NoticeType.newMessage
            ? account.pushMessage
            : account.pushMatch) &&
        (background || owner != _current?.id)) {
      for (final device in account.devices.keys) {
        _pushAttempts.add((deviceId: device, body: notice.item.body));
      }
    }
  }

  /// 커서는 소유자별로 공개된 목록에서만 해석합니다.
  Page<T> _page<T>(
    Iterable<T> source,
    String Function(T) id,
    int limit,
    String? cursor,
  ) {
    if (limit < 1 || limit > 50) throw ApiError.invalidInput;
    final it = source.iterator;
    if (cursor != null) {
      while (true) {
        if (!it.moveNext()) throw ApiError.invalidInput;
        if (id(it.current) == cursor) break;
      }
    }
    final items = <T>[];
    while (items.length < limit && it.moveNext()) {
      items.add(it.current);
    }
    return (
      items: List<T>.unmodifiable(items),
      nextCursor: it.moveNext() ? id(items.last) : null,
    );
  }

  Iterable<_Registration> _waiting(String owner) =>
      _entries.values.where((r) => r.owner == owner && r.waiting);
  Iterable<_Signal> _mine(String owner) =>
      _signals.values.where((m) => m.sides.containsKey(owner));
  _Signal _match(_Account a, String id) => _mine(
    a.id,
  ).firstWhere((m) => m.id == id, orElse: () => throw ApiError.notFound);
  _Signal _room(_Account a, String id) {
    final signal = _mine(
      a.id,
    ).firstWhere((m) => m.room == id, orElse: () => throw ApiError.notFound);
    if (!_canChat(signal, a.id) || !signal.revealed.contains(a.id)) {
      throw ApiError.chatUnavailable;
    }
    return signal;
  }

  List<_Notice> _inbox(String owner) => _notifications[owner] ?? const [];

  @override
  Future<HomeSummary> getHomeSummary() async {
    final id = _active.id;
    final notices = _inbox(id);
    return (
      registeredCount: _waiting(id).length,
      matchCount: _mine(id).length,
      unreadNotificationCount: notices.where((n) => !n.read).length,
      recentNotifications: notices.take(3).map((n) => n.item).toList(),
    );
  }

  @override
  Future<Page<WaitingUser>> listMyRegistrations({
    int limit = 20,
    String? cursor,
  }) async {
    final list = _waiting(_active.id).toList().reversed;
    return _page(
      list.map(
        (r) => WaitingUser(
          id: r.id,
          name: r.label,
          phone: maskedPhone(r.phone),
          registeredAt: r.createdAt,
        ),
      ),
      (r) => r.id,
      limit,
      cursor,
    );
  }

  @override
  Future<List<RegistrationResult>> registerContacts(
    List<RegistrationInput> contacts, {
    required String requestId,
  }) {
    final batch = List.of(contacts);
    return _write(
      'register',
      requestId,
      [
        for (final c in batch) [c.clientItemId, c.phoneNumber, c.label],
      ],
      (a) {
        if (batch.isEmpty ||
            batch.length > 50 ||
            batch.any(
              (c) =>
                  c.clientItemId.isEmpty ||
                  c.label.trim().isEmpty ||
                  c.label.trim().characters.length > 50,
            ) ||
            batch.map((c) => c.clientItemId).toSet().length != batch.length) {
          throw ApiError.invalidInput;
        }
        return List<RegistrationResult>.unmodifiable([
          for (final input in batch) _register(a, input),
        ]);
      },
    );
  }

  RegistrationResult _register(_Account owner, RegistrationInput input) {
    RegistrationResult result(RegistrationOutcome outcome, [String? id]) => (
      clientItemId: input.clientItemId,
      outcome: outcome,
      registrationId: id,
    );
    final phone = normalizePhone(input.phoneNumber);
    if (phone == null) return result(RegistrationOutcome.invalidNumber);
    if (!_virtual(phone)) return result(RegistrationOutcome.notAllowed);
    if (phone == owner.phone) return result(RegistrationOutcome.ownNumber);
    final key = (owner.id, phone);
    final previous = _entries[key];
    if (previous != null && !previous.cancelled) {
      return result(RegistrationOutcome.duplicate);
    }
    if (_blocks.containsKey(key)) return result(RegistrationOutcome.notAllowed);
    final registration = _Registration(
      _id(),
      owner.id,
      phone,
      input.label.trim(),
      now,
    );
    _entries[key] = registration;
    _hint(owner.id, 'REGISTRATION_CHANGED', registration.id);
    final target = _accounts[phone];
    // 비동기 구간 없이 상호 유효성, 계정 쌍 유일성, 양쪽 알림을 함께 확정합니다.
    if (target != null &&
        target.active &&
        owner.active &&
        !_blocked(owner, target)) {
      final opposite = _entries[(target.id, owner.phone)];
      final pair = _pair(owner.id, target.id);
      if (opposite != null &&
          !opposite.cancelled &&
          !_signals.containsKey(pair)) {
        final match = _Signal(_id(), now, {
          owner.id: registration,
          target.id: opposite,
        });
        _signals[pair] = match;
        registration.signal = match;
        opposite.signal = match;
        for (final id in match.sides.keys) {
          _notify(id, match, NoticeType.matchCreated);
          _hint(id, 'MATCH_CREATED', match.id);
        }
      }
    }
    return result(RegistrationOutcome.registered, registration.id);
  }

  @override
  Future<void> cancelRegistration(
    String registrationId, {
    required String requestId,
  }) => _write<void>('cancel', requestId, registrationId, (a) {
    // 공개 후에도 원본 등록에서 소유권과 매칭 여부를 한 번에 검사합니다.
    final entry = _entries.values.firstWhere(
      (r) => r.owner == a.id && r.id == registrationId && !r.cancelled,
      orElse: () => throw ApiError.notFound,
    );
    if (entry.signal != null) throw ApiError.conflict;
    entry.cancelled = true;
    _hint(a.id, 'REGISTRATION_CHANGED', registrationId);
  });

  bool _canChat(_Signal signal, String owner) =>
      signal.open && _byId(signal.other(owner)).active;

  /// 공개 상태에 따라 서버 측에서 필드를 제거합니다. 공개한 사람에게도 본인이 입력한 별칭만 반환합니다.
  MatchItem _card(String owner, _Signal m) {
    final visible = m.revealed.contains(owner);
    return MatchItem(
      id: m.id,
      state: m.restricted
          ? CardState.restricted
          : visible
          ? CardState.revealed
          : CardState.hidden,
      partnerContactLabel: visible ? m.sides[owner]!.label : null,
      matchedAt: visible ? m.createdAt : null,
      roomId: _canChat(m, owner) ? m.room : null,
    );
  }

  @override
  Future<Page<MatchItem>> listMyMatches({
    int limit = 20,
    String? cursor,
  }) async {
    final owner = _active.id;
    // 등록 순서/발생 순서를 비공개 카드의 순서로 사용하지 않습니다.
    final cards = _mine(owner).map((m) => _card(owner, m)).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return _page(cards, (m) => m.id, limit, cursor);
  }

  @override
  Future<MatchItem> revealMatch(
    String matchId, {
    required String requestId,
  }) async {
    final epoch = _generation;
    await _write<void>('reveal', requestId, matchId, (a) {
      final match = _match(a, matchId);
      _revealFor(a, match);
    });
    if (epoch != _generation) throw ApiError.unauthenticated;
    return _card(_active.id, _match(_active, matchId));
  }

  void _revealFor(_Account a, _Signal match) {
    final matchId = match.id;
    if (match.restricted || !_byId(match.other(a.id)).active) {
      throw ApiError.forbidden;
    }
    if (!match.revealed.add(a.id)) return;
    _hint(a.id, 'MATCH_UPDATED', matchId);
    if (match.revealed.length == 2 && match.room == null) {
      match.room = _id();
      for (final owner in match.sides.keys) {
        _notify(owner, match, NoticeType.chatReady);
        _hint(owner, 'CHAT_READY', match.room);
      }
    }
  }

  @override
  Future<Page<NotificationItem>> listMyNotifications({
    int limit = 20,
    String? cursor,
    bool unreadOnly = false,
  }) async {
    final items = _inbox(_active.id).where((i) => !unreadOnly || !i.read);
    return _page(items.map((i) => i.item), (i) => i.id, limit, cursor);
  }

  @override
  Future<int> markNotificationsRead(List<String> notificationIds) async {
    final owner = _active.id;
    final ids = notificationIds.toSet();
    final found = _inbox(owner).where((n) => ids.contains(n.id)).toList();
    if (ids.length != found.length) throw ApiError.notFound;
    var count = 0;
    for (final notice in found) {
      if (!notice.read) {
        notice.read = true;
        count++;
      }
    }
    if (count > 0) _hint(owner, 'NOTIFICATION_UPDATED');
    return count;
  }

  int _unread(_Signal m, String id) => m.messages
      .skip(m.readIndex[id] ?? 0)
      .where((msg) => msg.author != id)
      .length;
  @override
  Future<Page<ChatRoom>> listMyChatRooms({
    int limit = 20,
    String? cursor,
  }) async {
    final owner = _active.id;
    final list =
        [
          for (final match in _mine(owner))
            if (_canChat(match, owner))
              ChatRoom(
                id: match.room!,
                matchId: match.id,
                targetName: match.sides[owner]!.label,
                lastMessage: match.messages.lastOrNull?.content ?? '',
                lastMessageTime: match.messages.lastOrNull?.time,
                unreadCount: _unread(match, owner),
              ),
        ]..sort(
          (a, b) => (b.lastMessageTime ?? DateTime(0)).compareTo(
            a.lastMessageTime ?? DateTime(0),
          ),
        );
    return _page(list, (r) => r.id, limit, cursor);
  }

  Message _project(_Signal m, int index, String owner) {
    final msg = m.messages[index];
    final mine = owner == msg.author;
    return Message(
      id: msg.id,
      roomId: m.room!,
      content: msg.content,
      timestamp: msg.time,
      isMe: mine,
      readByOther: (m.readIndex[m.other(msg.author)] ?? 0) > index,
    );
  }

  @override
  Future<Page<Message>> listMessages(
    String roomId, {
    int limit = 20,
    String? cursor,
  }) async {
    final a = _active;
    final m = _room(a, roomId);
    final rows = m.messages.asMap().keys.toList().reversed.map(
      (i) => _project(m, i, a.id),
    );
    return _page(rows, (msg) => msg.id, limit, cursor);
  }

  @override
  Future<Message> sendMessage(
    String roomId, {
    required String clientMessageId,
    required String content,
  }) async {
    _room(_active, roomId);
    return _write('send', clientMessageId, [roomId, content], (a) {
      final m = _room(a, roomId);
      if (content.trim().isEmpty || content.characters.length > 2000) {
        throw ApiError.invalidInput;
      }
      final recipient = m.other(a.id);
      m.messages.add((
        id: _id(),
        author: a.id,
        content: content.trim(),
        time: now,
      ));
      _notify(recipient, m, NoticeType.newMessage);
      for (final id in m.sides.keys) {
        _hint(id, 'MESSAGE_CREATED', roomId);
      }
      return _project(m, m.messages.length - 1, a.id);
    });
  }

  @override
  Future<int> markRoomRead(
    String roomId, {
    required String throughMessageId,
  }) async {
    final owner = _active.id;
    final room = _room(_active, roomId);
    final index = room.messages.indexWhere((msg) => msg.id == throughMessageId);
    if (index < 0) throw ApiError.notFound;
    if (index + 1 > (room.readIndex[owner] ?? 0)) {
      room.readIndex[owner] = index + 1;
      for (final id in room.sides.keys) {
        _hint(id, 'READ_UPDATED', roomId);
      }
    }
    return _unread(room, owner);
  }

  /// 나가기·연락 철회·차단은 동일한 영구 중단 경로를 사용합니다.
  void _restrict(_Signal match) {
    if (match.restricted) return;
    match.restricted = true;
    for (final id in match.sides.keys) {
      if (match.room != null) _hint(id, 'ROOM_CLOSED', match.room);
      _hint(id, 'MATCH_UPDATED', match.id);
    }
  }

  @override
  Future<void> leaveChatRoom(String roomId, {required String requestId}) =>
      _write<void>(
        'leave',
        requestId,
        roomId,
        (a) => _restrict(_room(a, roomId)),
      );

  @override
  Future<Page<BlockItem>> listMyBlocks({int limit = 20, String? cursor}) async {
    final owner = _active.id;
    return _page(
      _blocks.entries
          .where((item) => item.key.$1 == owner)
          .map((e) => e.value)
          .toList()
          .reversed,
      (b) => b.id,
      limit,
      cursor,
    );
  }

  String _block(_Account a, String phone, {bool fromCard = false}) {
    if (a.phone == phone || !_virtual(phone)) throw ApiError.invalidInput;
    final block = _blocks.putIfAbsent(
      (a.id, phone),
      () => (
        id: _id(),
        label: fromCard ? '차단한 매칭' : maskedPhone(phone),
        createdAt: now,
      ),
    );
    final entry = _entries[(a.id, phone)];
    if (!fromCard && entry != null && entry.waiting) {
      entry.cancelled = true;
    }
    final target = _accounts[phone];
    if (target != null) {
      final signal = _signals[_pair(a.id, target.id)];
      if (signal != null) _restrict(signal);
    }
    _hint(a.id, 'REGISTRATION_CHANGED');
    return block.id;
  }

  @override
  Future<String> blockContact(String phone, {required String requestId}) =>
      _write(
        'blockContact',
        requestId,
        phone,
        (a) =>
            _block(a, normalizePhone(phone) ?? (throw ApiError.invalidInput)),
      );
  @override
  Future<String> blockMatch(String matchId, {required String requestId}) =>
      _write(
        'blockMatch',
        requestId,
        matchId,
        (a) => _block(a, _match(a, matchId).sides[a.id]!.phone, fromCard: true),
      );

  @override
  Future<String> reportMatch(
    String matchId, {
    required String reasonCode,
    String? details,
    List<String> messageIds = const [],
    required String requestId,
  }) => _write(
    'report',
    requestId,
    [matchId, reasonCode, details, messageIds],
    (a) {
      final signal = _match(a, matchId);
      if (reasonCode.trim().isEmpty ||
          messageIds.any((id) => !signal.messages.any((msg) => msg.id == id))) {
        throw ApiError.invalidInput;
      }
      final reportId = _id();
      _reports[reportId] = (
        author: a.id,
        matchId: matchId,
        reason: reasonCode,
        details: details,
        evidence: List.unmodifiable(messageIds),
      );
      return reportId;
    },
  );
  @override
  Future<void> unblockContact(String blockId, {required String requestId}) =>
      _write<void>('unblock', requestId, blockId, (a) {
        final block = _blocks.entries.firstWhere(
          (entry) => entry.key.$1 == a.id && entry.value.id == blockId,
          orElse: () => throw ApiError.notFound,
        );
        _blocks.remove(block.key);
        _hint(a.id, 'BLOCKS_UPDATED');
      });

  /// 계정 식별자가 같은 이용자의 번호가 바뀌는 상황을 모의합니다.
  /// 종전 번호를 향한 다른 사람의 등록을 새 소유자에게 승계하지 않습니다.
  @visibleForTesting
  Future<void> reassignTestNumber(String next) async {
    if (!kDebugMode) throw ApiError.forbidden;
    final user = _active;
    final target = normalizePhone(next);
    if (target == null || !_virtual(target) || _accounts.containsKey(target)) {
      throw ApiError.invalidInput;
    }
    final previous = user.phone;
    for (final signal in _mine(user.id).toList()) {
      _restrict(signal);
    }
    for (final entry in _entries.values) {
      if (entry.phone == previous || entry.owner == user.id) {
        entry.cancelled = true;
      }
    }
    _accounts.remove(previous);
    user.phone = target;
    _accounts[target] = user;
    user.requests.clear();
    await _save();
    _hint(user.id, 'REGISTRATION_CHANGED');
  }

  @override
  void _onDelete(_Account a) {
    for (final signal in _mine(a.id).toList()) {
      _restrict(signal);
    }
    for (final registration in _entries.values) {
      if (registration.phone == a.phone) registration.cancelled = true;
    }
    _entries.removeWhere((key, value) => key.$1 == a.id);
    _blocks.removeWhere((key, value) => key.$1 == a.id);
    _notifications.remove(a.id);
    if (_current == a) {
      _reauthorized = false;
    }
  }

  /// 디버그에서는 가상 계정의 반대 방향 등록과 확인을 독립적으로 재현합니다.
  Future<void> simulateReciprocal(String registrationId) async {
    if (!kDebugMode) throw ApiError.forbidden;
    final account = _active;
    final entry = _waiting(account.id).firstWhere(
      (r) => r.id == registrationId,
      orElse: () => throw ApiError.notFound,
    );
    final target = _accounts[entry.phone];
    if (target == null || !target.active || _blocked(account, target)) {
      throw ApiError.notFound;
    }
    _register(
      target,
      RegistrationInput(account.phone, label: '가상 연락처', clientItemId: _id()),
    );
  }

  Future<void> simulateReveal(String matchId) async {
    if (!kDebugMode) throw ApiError.forbidden;
    final a = _active;
    final m = _match(a, matchId);
    final other = _byId(m.other(a.id));
    if (!other.active || m.restricted) throw ApiError.forbidden;
    _revealFor(other, m);
  }

  Future<void> resetTestData() async {
    if (!kDebugMode) throw ApiError.forbidden;
    _entries.clear();
    _signals.clear();
    _notifications.clear();
    _blocks.clear();
    _reports.clear();
    _pushAttempts.clear();
    for (final account in _accounts.values) {
      account.requests.clear();
    }
  }
}
