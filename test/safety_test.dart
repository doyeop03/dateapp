import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/models/message.dart';
import 'package:my_test_app/screens/chat/room_messages.dart';
import 'server_contact_test.dart' show FakeContacts;

class SafetyFake extends FakeContacts {
  final events = StreamController<String>.broadcast();
  @override
  Stream<String> get signals => events.stream;
  bool blocked = false, seen = false;
  String? path;
  @override
  Future<({List<Message> items, String? cursor})> messages(
    String room,
    String partner, {
    String? cursor,
  }) async {
    if (blocked) throw '요청 실패 (HTTP 404)';
    return (
      items: <Message>[
        Message(
          id: '1',
          roomId: room,
          senderName: '나',
          content: '안녕',
          timestamp: DateTime(2026, 12, 28, 10),
          isMe: true,
          readByOther: seen,
        ),
      ],
      cursor: null,
    );
  }

  @override
  Future<void> safetyAction(String path, Map<String, Object> body) async {
    this.path = path;
  }
}

void main() {
  for (final leave in [false, true]) {
    testWidgets(leave ? '읽음 수신 및 채팅방 나가기' : '신고 후 방 유지, 상대방 차단 이벤트 수신 후 방 종료', (
      t,
    ) async {
      final api = SafetyFake();
      addTearDown(api.events.close);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => Navigator.push<bool>(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => RoomMessages(
                      api: api,
                      roomId: 'room',
                      matchId: 'pair',
                      partner: '시은',
                    ),
                  ),
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('열기'));
      if (leave) {
        expect(find.textContaining('읽음'), findsNothing);
        api.seen = true;
        api.events.add('receipt:room');
        await t.pump();
        await t.pumpAndSettle();
        expect(find.textContaining('읽음'), findsOneWidget);
        await tap(find.byTooltip('채팅방 나가기'));
        await tap(find.widgetWithText(FilledButton, '채팅방 나가기'));
        expect(api.path, 'rooms/room/leave');
        expect(find.text('열기'), findsOneWidget);
        return;
      }
      await tap(find.byTooltip('차단 및 신고'));
      await tap(find.text('신고하기'));
      await tap(find.widgetWithText(FilledButton, '신고'));
      expect(api.path, 'matches/pair/report');
      expect(find.text('시은'), findsOneWidget);
      api.blocked = true;
      api.events.add('access');
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('열기'), findsOneWidget);
    });
  }
}
