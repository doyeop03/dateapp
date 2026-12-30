import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/models/notification_item.dart';
import 'package:my_test_app/models/match_item.dart';
import 'package:my_test_app/models/user_profile.dart';
import 'package:my_test_app/services/auth_service.dart';
import 'package:my_test_app/services/mock_auth_backend.dart';
import 'package:my_test_app/services/match_service.dart';
import 'package:my_test_app/services/storage_service.dart';

void main() {
  late MockMatchService api;
  late DateTime now;
  late MemorySession session;
  const a = '01000000001', b = '01000000002', c = '01000000003';
  int seq = 0;
  String key() => 'req_${++seq}';
  setUp(() {
    now = DateTime.utc(2026, 12, 20);
    session = MemorySession();
    api = MockMatchService(
      latency: Duration.zero,
      clock: () => now,
      storage: session,
    );
  });
  Future<void> login(String phone) async {
    await api.signOut();
    final request = await api.requestPhoneCode(phone);
    await api.verifyPhoneCode(
      challengeId: request.challengeId,
      code: request.testCode!,
    );
  }

  Future<RegistrationResult> register(
    String phone, {
    String? id,
    String label = '내 별칭',
  }) async => (await api.registerContacts([
    RegistrationInput(phone, label: label, clientItemId: 'one'),
  ], requestId: id ?? key())).single;

  Future<String> mutual() async {
    await login(a);
    await register(b, label: '내가 저장한 B');
    await login(b);
    await register(a, label: '내가 저장한 A');
    return (await api.listMyMatches()).items.single.id;
  }

  Future<String> open() async {
    final id = await mutual();
    await api.revealMatch(id, requestId: key());
    await login(a);
    return (await api.revealMatch(id, requestId: key())).roomId!;
  }

  test('A → B 단방향 등록은 B에게 알림이나 등록 이벤트를 만들지 않는다', () async {
    await login(a);
    final result = await register(b, id: 'repeat');
    expect(result.outcome, RegistrationOutcome.registered);
    expect(await register(b, id: 'repeat'), result);
    expect(
      await register('+82 10-0000-0002').then((r) => r.outcome),
      RegistrationOutcome.duplicate,
    );
    await expectLater(register(c, id: 'repeat'), throwsA(ApiError.conflict));
    expect((await register(a)).outcome, RegistrationOutcome.ownNumber);
    expect(
      (await register('01a-***')).outcome,
      RegistrationOutcome.invalidNumber,
    );
    expect((await api.listMyMatches()).items, isEmpty);
    await login(b);
    expect((await api.listMyRegistrations()).items, isEmpty);
    expect((await api.listMyNotifications()).items, isEmpty);
    expect((await api.listMyMatches()).items, isEmpty);
    await expectLater(
      api.cancelRegistration(result.registrationId!, requestId: key()),
      throwsA(ApiError.notFound),
    );
  });

  test('미가입자 등록 후 가입, 적격성 확인과 가상 세션 복원', () async {
    const d = '010-0000-0010';
    await login(a);
    await register(d);
    await login(d);
    expect((await api.getMyProfile()).state, AccountState.incomplete);
    await expectLater(api.listMyMatches(), throwsA(ApiError.profileRequired));
    await expectLater(
      api.createMyProfile(
        termsVersion: '',
        privacyVersion: 'mock',
        requestId: key(),
      ),
      throwsA(ApiError.invalidInput),
    );
    final profile = await api.createMyProfile(
      termsVersion: 'mock',
      privacyVersion: 'mock',
      requestId: 'signup',
    );
    expect(profile.displayName, isNull);
    expect(
      (await api.createMyProfile(
        termsVersion: 'mock',
        privacyVersion: 'mock',
        requestId: 'signup',
      )).id,
      profile.id,
    );
    await expectLater(register(a), throwsA(ApiError.ineligible));
    await api.setMockEligibility(Eligibility.ineligible);
    await expectLater(api.listMyChatRooms(), throwsA(ApiError.ineligible));
    await api.setMockEligibility(Eligibility.verified);
    expect((await api.listMyMatches()).items, isEmpty);
    await register(a);
    expect((await api.listMyMatches()).items, hasLength(1));
    final restored = MockMatchService(storage: session, clock: () => now);
    expect(await restored.restoreSession(), isTrue);
    expect((await restored.getMyProfile()).profile!.id, profile.id);
    now = now.add(const Duration(days: 1));
    expect(await restored.restoreSession(), isFalse);
    await expectLater(
      restored.getMyProfile(),
      throwsA(ApiError.unauthenticated),
    );
    expect(session.value, isNull);
  });

  test('SMS 실패와 재전송, 만료, 본인 재확인 후 탈퇴', () async {
    final first = await api.requestPhoneCode(a);
    await expectLater(api.requestPhoneCode(a), throwsA(isA<RetryAfter>()));
    await expectLater(
      api.verifyPhoneCode(challengeId: first.challengeId, code: '111111'),
      throwsA(ApiError.invalidCode),
    );
    now = now.add(const Duration(minutes: 4));
    await expectLater(
      api.verifyPhoneCode(
        challengeId: first.challengeId,
        code: first.testCode!,
      ),
      throwsA(ApiError.codeExpired),
    );
    await login(a);
    await expectLater(
      api.requestAccountDeletion(requestId: 'delete'),
      throwsA(ApiError.forbidden),
    );
    await expectLater(api.requestPhoneCode(b), throwsA(ApiError.forbidden));
    final second = await api.requestPhoneCode(a);
    await api.verifyPhoneCode(
      challengeId: second.challengeId,
      code: second.testCode!,
    );
    expect(await api.requestAccountDeletion(requestId: 'delete'), 'ACCEPTED');
    expect((await api.getMyProfile()).state, AccountState.deletePending);
    await expectLater(api.getHomeSummary(), throwsA(ApiError.ineligible));
    expect(session.value, isNull);
  });

  test('동시 재시도에도 한 쌍만 생성하고 개인별 공개 전에는 등록을 그대로 유지한다', () async {
    await login(a);
    await register(b, label: '내 친구 B');
    await login(b);
    await Future.wait([
      register(a, id: 'one', label: '캠퍼스 A'),
      register(a, id: 'two', label: '다른 별칭'),
    ]);
    final hidden = (await api.listMyMatches()).items.single;
    final notice = (await api.listMyNotifications()).items.single;
    expect(hidden.state, CardState.hidden);
    expect(hidden.partnerContactLabel, isNull);
    expect(hidden.matchedAt, isNull);
    expect(hidden.roomId, isNull);
    expect(hidden.canChat, isFalse);
    expect((await api.listMyRegistrations()).items.single.name, '캠퍼스 A');
    expect((await api.getHomeSummary()).registeredCount, 1);
    expect((await api.getHomeSummary()).unreadNotificationCount, 1);
    expect(await api.markNotificationsRead([notice.id]), 1);
    expect(await api.markNotificationsRead([notice.id]), 0);
    final first = await api.revealMatch(hidden.id, requestId: key());
    expect(first.partnerContactLabel, '캠퍼스 A');
    expect(first.matchedAt, isNotNull);
    expect(first.canChat, isFalse);
    expect((await api.listMyRegistrations()).items, isEmpty);
    expect((await api.listMyChatRooms()).items, isEmpty);
    await login(a);
    expect((await api.listMyNotifications()).items, hasLength(1));
    expect((await api.listMyMatches()).items.single.state, CardState.hidden);
    expect((await api.listMyRegistrations()).items, hasLength(1));
    final list = await Future.wait([
      for (var i = 0; i < 3; i++) api.revealMatch(hidden.id, requestId: key()),
    ]);
    expect(list.map((card) => card.roomId).toSet(), hasLength(1));
    expect(list.first.partnerContactLabel, '내 친구 B');
    final room = (await api.listMyChatRooms()).items.single;
    expect(room.id, list.first.roomId);
    expect((await api.listMyNotifications()).items, hasLength(2));
    await login(c);
    await expectLater(
      api.revealMatch(hidden.id, requestId: key()),
      throwsA(ApiError.notFound),
    );
    await expectLater(api.listMessages(room.id), throwsA(ApiError.notFound));
    await expectLater(
      api.markNotificationsRead([notice.id]),
      throwsA(ApiError.notFound),
    );
    await expectLater(
      api.reportMatch(hidden.id, reasonCode: 'SPAM', requestId: key()),
      throwsA(ApiError.notFound),
    );
    expect((await api.listMyMatches()).items, isEmpty);
  });

  test('매칭 전 취소는 재시도해도 성공하고 이후 반대 등록만으로는 매칭되지 않는다', () async {
    await login(a);
    final first = await register(b);
    await api.cancelRegistration(first.registrationId!, requestId: 'cancel');
    await api.cancelRegistration(first.registrationId!, requestId: 'cancel');
    expect((await api.listMyRegistrations()).items, isEmpty);
    await login(b);
    await register(a);
    expect((await api.listMyMatches()).items, isEmpty);
    expect((await api.listMyNotifications()).items, isEmpty);
  });

  test('매칭 직후부터 양측 공개 이후까지 기존 등록 ID로도 취소할 수 없다', () async {
    final id = await mutual();
    final bEntry = (await api.listMyRegistrations()).items.single.id;
    Future<void> rejectCancel(String entry) => expectLater(
      api.cancelRegistration(entry, requestId: key()),
      throwsA(ApiError.conflict),
    );

    await rejectCancel(bEntry);
    expect((await api.listMyRegistrations()).items.single.id, bEntry);
    expect((await api.listMyMatches()).items.single.state, CardState.hidden);
    final first = await api.revealMatch(id, requestId: 'first');
    expect(first.partnerContactLabel, '내가 저장한 A');
    expect(first.canChat, isFalse);
    expect((await api.listMyRegistrations()).items, isEmpty);
    await rejectCancel(bEntry);
    await login(a);
    final aEntry = (await api.listMyRegistrations()).items.single.id;
    await rejectCancel(aEntry);
    final hidden = (await api.listMyMatches()).items.single;
    expect(hidden.state, CardState.hidden);
    expect(hidden.partnerContactLabel, isNull);
    expect(hidden.roomId, isNull);
    expect((await api.listMyChatRooms()).items, isEmpty);
    expect(
      (await api.listMyNotifications()).items.single.type,
      NoticeType.matchCreated,
    );

    final card = await api.revealMatch(id, requestId: 'second');
    expect(card.partnerContactLabel, '내가 저장한 B');
    expect(card.canChat, isTrue);
    await rejectCancel(aEntry);
    for (final phone in [a, b]) {
      await login(phone);
      final retry = await api.revealMatch(
        id,
        requestId: phone == a ? 'second' : 'first',
      );
      expect(retry.roomId, card.roomId);
      expect((await api.revealMatch(id, requestId: key())).roomId, card.roomId);
      expect((await api.listMyChatRooms()).items.single.id, card.roomId);
      expect((await api.listMyRegistrations()).items, isEmpty);
      expect((await api.listMyMatches()).items.single.id, id);
      final notices = (await api.listMyNotifications()).items;
      expect(notices.map((n) => n.type), [
        NoticeType.chatReady,
        NoticeType.matchCreated,
      ]);
      expect(notices.first.roomId, card.roomId);
    }
  });

  for (final restriction in ['leave', 'block']) {
    test('텍스트 읽음, 중복 전송, 신고와 $restriction 이후 접근 종료', () async {
      final room = await open();
      final match = (await api.listMyMatches()).items.single;
      Future<dynamic> send(String id, String content) =>
          api.sendMessage(room, clientMessageId: id, content: content);
      final first = await send('m1', '안녕하세요');
      final again = await send('m1', '안녕하세요');
      expect(again.id, first.id);
      await expectLater(send('m1', '다른 내용'), throwsA(ApiError.conflict));
      await expectLater(send('m2', ' '), throwsA(ApiError.invalidInput));
      await expectLater(send('m2', 'a' * 2001), throwsA(ApiError.invalidInput));
      final second = await send('m2', '반가워요');
      await login(b);
      expect((await api.listMyChatRooms()).items.single.unreadCount, 2);
      final newest = await api.listMessages(room, limit: 1);
      expect(newest.items.single.id, second.id);
      expect(newest.items.single.isMe, isFalse);
      final older = await api.listMessages(
        room,
        limit: 1,
        cursor: newest.nextCursor,
      );
      expect(older.items.single.id, first.id);
      expect(await api.markRoomRead(room, throughMessageId: second.id), 0);
      expect(await api.markRoomRead(room, throughMessageId: first.id), 0);
      await api.reportMatch(
        match.id,
        reasonCode: 'SPAM',
        messageIds: [first.id],
        requestId: key(),
      );
      await expectLater(
        api.reportMatch(
          match.id,
          reasonCode: 'SPAM',
          messageIds: ['foreign'],
          requestId: key(),
        ),
        throwsA(ApiError.invalidInput),
      );
      if (restriction == 'leave') {
        await api.leaveChatRoom(room, requestId: key());
      } else {
        final block = await api.blockMatch(match.id, requestId: key());
        await api.unblockContact(block, requestId: key());
      }
      final count = (await api.listMyNotifications()).items.length;
      await login(a);
      expect((await api.listMyChatRooms()).items, isEmpty);
      await expectLater(send('m3', '안녕'), throwsA(ApiError.chatUnavailable));
      await expectLater(
        api.listMessages(room),
        throwsA(ApiError.chatUnavailable),
      );
      expect(
        (await api.listMyMatches()).items.single.state,
        CardState.restricted,
      );
      await login(b);
      expect((await api.listMyNotifications()).items, hasLength(count));
      expect((await api.listMyChatRooms()).items, isEmpty);
    });
  }
  test('차단·해제 후 기존 등록은 자동 연결되지 않는다', () async {
    await login(a);
    final block = await api.blockContact(b, requestId: key());
    await login(b);
    expect((await register(a)).outcome, RegistrationOutcome.registered);
    expect((await api.listMyNotifications()).items, isEmpty);
    await login(a);
    expect((await api.listMyBlocks()).items.single.id, block);
    expect((await register(b)).outcome, RegistrationOutcome.notAllowed);
    await api.unblockContact(block, requestId: key());
    expect((await api.listMyMatches()).items, isEmpty);
  });

  test('비공개 카드 차단은 번호를 표시하지 않고 해제로 채팅이 열리지 않는다', () async {
    final id = await mutual();
    final block = await api.blockMatch(id, requestId: key());
    final item = (await api.listMyBlocks()).items.single;
    expect(item.label, isNot(contains('0001')));
    expect(item.label, isNot(contains('내가 저장한 A')));
    expect(
      (await api.listMyMatches()).items.single.partnerContactLabel,
      isNull,
    );
    await api.unblockContact(block, requestId: key());
    await login(a);
    expect((await api.listMyRegistrations()).items, hasLength(1));
    expect((await api.listMyMatches()).items.single.matchedAt, isNull);
    expect((await api.listMyChatRooms()).items, isEmpty);
    expect((await api.listMyNotifications()).items, hasLength(1));
  });

  test('번호 변경과 재할당으로 이전 등록이 다른 소유자에게 이어지지 않는다', () async {
    await login(a);
    await register(b);
    await login(b);
    final old = (await api.getMyProfile()).profile!.id;
    await api.reassignTestNumber('01000000009');
    await login(b);
    await api.createMyProfile(
      termsVersion: 'mock-v0.2',
      privacyVersion: 'mock-v0.2',
      requestId: key(),
    );
    await api.setMockEligibility(Eligibility.verified);
    expect((await api.getMyProfile()).profile!.id, isNot(old));
    await register(a);
    expect((await api.listMyMatches()).items, isEmpty);
    await login(a);
    expect((await api.listMyMatches()).items, isEmpty);
  });

  test('세션 만료 및 잘못된 인증번호 재사용 방지', () async {
    final challenge = await api.requestPhoneCode(a);
    await api.verifyPhoneCode(
      challengeId: challenge.challengeId,
      code: challenge.testCode!,
    );
    await expectLater(
      api.verifyPhoneCode(
        challengeId: challenge.challengeId,
        code: challenge.testCode!,
      ),
      throwsA(ApiError.codeExpired),
    );
    await api.updateMyProfile(
      displayName: '나',
      pushMatch: true,
      pushMessage: false,
    );
    await api.upsertPushDevice(
      deviceId: 'test-device',
      token: 'mock',
      platform: 'ANDROID',
    );
    await api.removePushDevice('test-device');
    expect((await api.getMyProfile()).profile!.pushMatch, isTrue);
    await api.signOut();
    expect(session.value, isNull);
    expect(await api.restoreSession(), isFalse);
    await expectLater(api.getHomeSummary(), throwsA(ApiError.unauthenticated));
  });

  test('등록 이벤트와 일반 알림은 분리하고, 장치 설정에 맞는 푸시만 시도한다', () async {
    await login(a);
    await api.updateMyProfile(pushMatch: true, pushMessage: false);
    await api.upsertPushDevice(deviceId: 'd', token: 'mock', platform: 'IOS');
    await register(b);
    expect(api.pushAttempts, isEmpty);
    await login(b);
    await register(a);
    expect(api.pushAttempts, hasLength(1));
    expect(api.pushAttempts.first.body, isNot(contains('내 별칭')));
    expect(api.pushAttempts.first.body, isNot(contains('010')));
    final signal = (await api.listMyMatches()).items.single;
    await api.revealMatch(signal.id, requestId: key());
    expect(api.pushAttempts, hasLength(1));
    await login(a);
    final card = await api.revealMatch(signal.id, requestId: key());
    await login(b);
    await api.sendMessage(
      card.roomId!,
      clientMessageId: 'virtual-1',
      content: '숨겨야 하는 본문',
    );
    expect(api.pushAttempts, hasLength(1));
    await login(a);
    final inbox = (await api.listMyNotifications()).items;
    expect(inbox, hasLength(3));
    expect(inbox.first.body, isNot(contains('숨겨야 하는 본문')));
    await api.updateMyProfile(pushMessage: true);
    await api.removePushDevice('d');
    await login(b);
    await api.sendMessage(
      card.roomId!,
      clientMessageId: 'virtual-2',
      content: '등록 해제 후',
    );
    expect(api.pushAttempts, hasLength(1));
  });

  test('등록 중 재시도와 동시 공개가 단일 매칭과 단일 채팅방만 생성한다', () async {
    await login(a);
    await register(b);
    await login(b);
    final values = await Future.wait([
      register(a, id: 'same'),
      register(a, id: 'same'),
    ]);
    expect(values.first.registrationId, values.last.registrationId);
    final card = (await api.listMyMatches()).items.single;
    final events = (await api.listMyNotifications()).items;
    expect(events, hasLength(1));
    await api.revealMatch(card.id, requestId: 'show');
    await login(a);
    await Future.wait([
      api.revealMatch(card.id, requestId: 'check'),
      api.revealMatch(card.id, requestId: 'check'),
    ]);
    expect((await api.listMyChatRooms()).items, hasLength(1));
    final room = (await api.listMyChatRooms()).items.single.id;
    await api.leaveChatRoom(room, requestId: 'exit');
    await api.leaveChatRoom(room, requestId: 'exit');
    expect((await api.listMyChatRooms()).items, isEmpty);
  });

  test('인증 요청 제한과 세션 만료 뒤에는 재로그인이 필요하다', () async {
    await api.requestPhoneCode(a);
    await expectLater(api.requestPhoneCode(a), throwsA(isA<RetryAfter>()));
    await api.signOut();
    await login(a);
    await api.updateMyProfile(
      displayName: '본인 표시',
      pushMatch: true,
      pushMessage: true,
    );
    final again = MockMatchService(storage: session, clock: () => now);
    expect(await again.restoreSession(), isTrue);
    expect((await again.getMyProfile()).profile!.displayName, '본인 표시');
    now = now.add(const Duration(hours: 13));
    await expectLater(api.getMyProfile(), throwsA(ApiError.unauthenticated));
    expect(await again.restoreSession(), isFalse);
    expect(session.value, isNull);
  });

  test('제3자에겐 매칭 조회·채팅·차단·신고 및 알림 변경 권한이 없다', () async {
    final room = await open();
    final match = (await api.listMyMatches()).items.single;
    final first = (await api.listMyNotifications()).items.first;
    final blocked = await api.blockContact(c, requestId: key());
    final evidence = await api.sendMessage(
      room,
      clientMessageId: 'only-my-room',
      content: '비공개',
    );
    await login(c);
    await expectLater(
      api.sendMessage(room, clientMessageId: 'wrong', content: 'x'),
      throwsA(ApiError.notFound),
    );
    await expectLater(
      api.markRoomRead(room, throughMessageId: evidence.id),
      throwsA(ApiError.notFound),
    );
    await expectLater(api.listMessages(room), throwsA(ApiError.notFound));
    await expectLater(
      api.unblockContact(blocked, requestId: key()),
      throwsA(ApiError.notFound),
    );
    await expectLater(
      api.blockMatch(match.id, requestId: key()),
      throwsA(ApiError.notFound),
    );
    await expectLater(
      api.reportMatch(
        match.id,
        reasonCode: 'OTHER',
        messageIds: [evidence.id],
        requestId: key(),
      ),
      throwsA(ApiError.notFound),
    );
    await expectLater(
      api.markNotificationsRead([first.id]),
      throwsA(ApiError.notFound),
    );
    expect((await api.listMyChatRooms()).items, isEmpty);
    expect((await api.listMyNotifications()).items, isEmpty);
    expect((await api.listMyBlocks()).items, isEmpty);
    await login(a);
    expect((await api.listMyBlocks()).items, hasLength(1));
    expect((await api.listMyNotifications()).items.first.isRead, isFalse);
  });

  test('같은 대기 목록에서 미매칭 등록만 취소하고 매칭된 항목은 공개 전까지 유지한다', () async {
    await login(a);
    final matched = await register(b);
    final other = await register(c);
    final before = (await api.listMyRegistrations()).items;
    await login(b);
    await register(a);
    await login(a);
    final after = (await api.listMyRegistrations()).items;
    expect(after.map((r) => r.id), before.map((r) => r.id));
    await expectLater(
      api.cancelRegistration(matched.registrationId!, requestId: key()),
      throwsA(ApiError.conflict),
    );
    await api.cancelRegistration(other.registrationId!, requestId: key());
    expect(
      (await api.listMyRegistrations()).items.single.id,
      matched.registrationId,
    );
    expect((await register(b)).outcome, RegistrationOutcome.duplicate);
    expect((await register(c)).outcome, RegistrationOutcome.registered);
    expect((await api.listMyMatches()).items.single.state, CardState.hidden);
    expect((await api.listMyNotifications()).items, hasLength(1));
  });

  test('메시지를 ID 기준으로 최신순 조회하고 기존 읽음 이벤트를 재처리해도 감소하지 않는다', () async {
    final room = await open();
    final latest = await api.sendMessage(
      room,
      clientMessageId: '1',
      content: '가상 A',
    );
    await login(b);
    final stream = api.onRoomStateChanged(room);
    final reading = stream.first;
    expect(await api.markRoomRead(room, throughMessageId: latest.id), 0);
    final event = await reading.timeout(const Duration(seconds: 2));
    expect(event.type, 'READ_UPDATED');
    await login(a);
    expect((await api.listMessages(room)).items.single.readByOther, isTrue);
  });
}
