import 'package:my_test_app/models/notification_item.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:my_test_app/models/message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/screens/friend/server_registrations_screen.dart';
import 'package:my_test_app/services/local_sig_api.dart';
import 'package:my_test_app/models/waiting_user.dart';

class FakeContacts extends LocalSigApi {
  @override
  Future<AccountProfile> profile() async =>
      const AccountProfile('박상우', '01000000002');
  @override
  Future<({List<Message> items, String? cursor})> messages(
    String room,
    String partner, {
    String? cursor,
  }) async => (items: <Message>[], cursor: null);
  @override
  Future<Message> sendMessage(String room, String key, String text) async =>
      Message(
        id: '1',
        roomId: room,
        senderName: '나',
        content: text,
        timestamp: DateTime.now(),
        isMe: true,
      );
  int count = 0;
  @override
  Future<List<RoomSummary>> rooms() async => [
    if (roomId != null)
      (
        id: roomId!,
        matchId: 'm',
        label: '시은이',
        last: null,
        at: null,
        unread: count,
      ),
  ];
  bool revealed = false;
  String? roomId;
  @override
  Future<List<SignalCard>> matchCards() async => [
    revealed
        ? SignalCard(
            'm',
            'REVEALED',
            label: '시은이',
            roomId: roomId,
            matchedAt: DateTime(2026, 12, 28),
          )
        : const SignalCard('m', 'HIDDEN'),
  ];
  @override
  Future<void> revealMatch(String id) async {
    revealed = true;
    users.clear();
  }

  final attempts = <String>[];
  @override
  Future<void> cancelRegistration(String id, String requestId) async {
    attempts.add(requestId);
    if (attempts.length == 1) throw Exception();
    users.removeWhere((u) => u.id == id);
  }

  final ids = <String>[];
  final users = <WaitingUser>[];
  @override
  Future<List<WaitingUser>> registrations() async => users;
  @override
  Future<String> registerContact(
    String requestId,
    String label,
    String phone,
  ) async {
    ids.add(requestId);
    if (phone == '01000000002') return 'SELF_REGISTRATION';
    if (users.isNotEmpty) return 'DUPLICATE';
    if (ids.length == 2) throw Exception();
    users.add(
      WaitingUser(
        id: '5',
        name: label,
        phone: phone,
        registeredAt: DateTime.now(),
      ),
    );
    return 'ACCEPTED';
  }
}

class LiveApi extends FakeContacts {
  @override
  Future<List<RoomSummary>> rooms() async => [
    if (roomId != null)
      (
        id: roomId!,
        matchId: 'm',
        label: '시은이',
        last: history.firstOrNull?.content,
        at: DateTime(2026, 12, 28, 14, 5),
        unread: count,
      ),
  ];
  final events = StreamController<String>.broadcast();
  final history = <Message>[];

  @override
  Stream<String> get signals => events.stream;
  @override
  Future<Map<String, int>> unread() async => {'r': count};
  @override
  Future<void> markRead(String room, String id) async {
    count = 0;
    events.add('read:r');
  }

  @override
  Future<({List<Message> items, String? cursor})> messages(
    String room,
    String partner, {
    String? cursor,
  }) async => (items: [...history], cursor: null);
  void deliver(String text) {
    count++;
    history.insert(
      0,
      Message(
        id: '${history.length + 1}',
        roomId: 'r',
        senderName: '시은이',
        content: text,
        timestamp: DateTime.now(),
        isMe: false,
      ),
    );
    events.add('message:r');
  }
}

class NoticeApi extends LiveApi {
  bool read = false;
  @override
  Future<NoticeBatch> notices({
    String? cursor,
    bool unreadOnly = false,
    int limit = 20,
  }) async => (
    items: [
      if (!unreadOnly || !read)
        Notice.fromJson({
          'notificationId': '11',
          'type': 'CHAT_READY',
          'roomId': 'r',
          'title': '채팅방 생성',
          'body': '이제 대화를 시작할 수 있어요.',
          'createdAt': '2026-12-28T10:00:00Z',
          'isRead': read,
        }),
    ],
    cursor: null,
    unread: read ? 0 : 1,
  );
  @override
  Future<void> readNotice(String id) async {
    expect(id, '11');
    read = true;
  }
}

void main() {
  testWidgets('종 알림을 누르면 읽음 처리 후 해당 방 진입', (tester) async {
    final api = NoticeApi()
      ..revealed = true
      ..roomId = 'r';
    addTearDown(api.close);
    addTearDown(api.events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: ServerRegistrationsScreen(api: api, phone: '01000000002'),
      ),
    );
    await tester.pumpAndSettle();
    api.events.add('sync');
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('알림'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('안 읽은 알림만'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('채팅방 생성'));
    await tester.pumpAndSettle();
    expect(api.read, isTrue);
    expect(find.text('아직 메시지가 없어요.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);
  });

  testWidgets('다른 탭에서 수신 알림, 채팅방 입장 후 읽음 및 자동 수신', (tester) async {
    final api = LiveApi()
      ..revealed = true
      ..roomId = 'r';
    addTearDown(api.close);
    addTearDown(api.events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: ServerRegistrationsScreen(api: api, phone: '01000000002'),
      ),
    );
    await tester.pumpAndSettle();
    api.deliver('첫 메시지');
    await tester.pumpAndSettle();
    expect(find.text('새 메시지가 도착했어요.'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('채팅'));
    await tester.pumpAndSettle();
    expect(find.text('첫 메시지'), findsOneWidget);
    expect(find.text('12/28 14:05'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('r')));
    await tester.pumpAndSettle();
    expect(api.count, 0);
    expect(find.text('첫 메시지'), findsOneWidget);
    api.deliver('두 번째');
    await tester.pumpAndSettle();
    expect(find.text('두 번째'), findsOneWidget);
    expect(api.count, 0);
    api.events.add('sync');
    await tester.pumpAndSettle();
    expect(find.text('두 번째'), findsOneWidget);
  });
  testWidgets('카드 확인은 나중에 선택하면 보류되고 확인 후에만 날짜가 보인다', (tester) async {
    final api = FakeContacts();
    addTearDown(api.close);
    api.users.add(
      WaitingUser(
        id: '1',
        name: '시은이',
        phone: '010-****-0002',
        registeredAt: DateTime.now(),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ServerRegistrationsScreen(api: api, phone: '01000000003'),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('친구추가');
    await tap('새로운 시그널이 도착했어요.');
    await tap('나중에');
    expect(api.revealed, isFalse);
    expect(find.text('등록 취소'), findsNothing);
    await tap('새로운 시그널이 도착했어요.');
    await tap('확인하기');
    expect(find.text('시은이'), findsOneWidget);
    expect(find.textContaining('2026년 12월 28일'), findsOneWidget);
    await tap('채팅');
    expect(find.text('아직 열린 채팅방이 없어요.'), findsOneWidget);
    api.roomId = 'room-1';
    await tester.tap(find.byTooltip('채팅방 새로고침'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('room-1')), findsOneWidget);
    await tap('시은이');
    expect(find.text('아직 메시지가 없어요.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '안녕!');
    await tester.tap(find.byTooltip('메시지 보내기'));
    await tester.pumpAndSettle();
    expect(find.text('안녕!'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
    tester.testTextInput.enterText('바로 다음 메시지');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.text, isEmpty);
    tester.testTextInput.enterText('연속 입력');
    await tester.pump();
    expect(field.controller!.text, '연속 입력');
    field.controller!.clear();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('등록 취소'), findsNothing);
  });

  testWidgets('취소 확인, 재시도 및 목록 갱신', (tester) async {
    final api = FakeContacts();
    addTearDown(api.close);
    api.users.add(
      WaitingUser(
        id: '3',
        canCancel: true,
        name: '친구',
        phone: '010-****-0005',
        registeredAt: DateTime.now(),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ServerRegistrationsScreen(api: api, phone: '01000000002'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('친구추가'));
    await tester.pumpAndSettle();
    expect(find.text('새로운 시그널이 도착했어요.'), findsOneWidget);
    for (final choice in ['유지', '취소 확정', '취소 확정']) {
      await tester.tap(find.text('등록 취소'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      if (choice == '유지') expect(api.attempts, isEmpty);
    }
    expect(api.attempts.length, 2);
    expect(api.attempts.first, api.attempts.last);
    expect(find.text('등록한 번호가 없어요.'), findsOneWidget);
  });

  testWidgets('등록 검증, 재시도, 목록 갱신과 중복 처리', (tester) async {
    final api = FakeContacts();
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: ServerRegistrationsScreen(api: api, phone: '01000000002'),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    await tap('친구추가');
    await tap('연락처 등록');
    await tester.enterText(find.byType(TextField).first, ' 친구 ');
    await tester.enterText(find.byType(TextField).last, '123');
    await tap('등록');
    expect(api.ids, isEmpty);
    await tester.enterText(find.byType(TextField).last, '01000000002');
    await tap('등록');
    expect(find.textContaining('본인 번호'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '010-0000-0003');
    await tap('등록');
    await tap('등록');
    expect(api.ids[1], api.ids[2]);
    expect(api.ids[0], isNot(api.ids[1]));
    expect(find.text('친구'), findsOneWidget);
    expect(api.users.single.phone, '01000000003');
    await tap('연락처 등록');
    await tester.enterText(find.byType(TextField).first, '친구');
    await tester.enterText(find.byType(TextField).last, '01000000003');
    await tap('등록');
    expect(find.textContaining('이미 등록'), findsOneWidget);
  });
}
