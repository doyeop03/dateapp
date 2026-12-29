import '../models/message.dart';
import 'dart:async';
import '../models/notification_item.dart';
import 'dart:convert';
import 'dart:io';
import '../models/waiting_user.dart';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

class AccountProfile {
  final String name, phone;
  final DateTime? joinedAt, consentedAt;
  const AccountProfile(
    this.name,
    this.phone, {
    this.joinedAt,
    this.consentedAt,
  });
  factory AccountProfile.fromJson(Map<String, dynamic> data) {
    DateTime? date(String key) =>
        DateTime.tryParse(data[key] as String? ?? '')?.toLocal();
    return AccountProfile(
      data['name'],
      data['phoneNumber'],
      joinedAt: date('joinedAt'),
      consentedAt: date('consentedAt'),
    );
  }
  String get maskedPhone => phone.length < 4
      ? '비공개'
      : '010-****-${phone.substring(phone.length - 4)}';
  String get dateLabel {
    final date = joinedAt ?? consentedAt;
    if (date == null) return '가입일 기록 없음';
    return '${joinedAt != null ? "가입일" : "약관 동의일"} · ${date.year}년 ${date.month}월 ${date.day}일';
  }
}

class SignalCard {
  final String id, state;
  final String? label, roomId;
  final DateTime? matchedAt;
  const SignalCard(
    this.id,
    this.state, {
    this.label,
    this.matchedAt,
    this.roomId,
  });
  factory SignalCard.fromJson(Map<String, dynamic> data) {
    final revealed = data['state'] == 'REVEALED';
    return SignalCard(
      data['matchId'],
      data['state'],
      roomId: revealed && data['canChat'] == true
          ? data['roomId'] as String?
          : null,
      label: revealed ? data['partnerContactLabel'] : null,
      matchedAt: revealed ? DateTime.parse(data['matchedAt']).toLocal() : null,
    );
  }
}

class RegistrationLocked implements Exception {}

class SessionExpired implements Exception {}

typedef RoomSummary = ({
  String id,
  String matchId,
  String label,
  String? last,
  DateTime? at,
  int unread,
});

class LocalSigApi {
  Future<List<RoomSummary>> rooms() async {
    final data = await _request('rooms').timeout(const Duration(seconds: 10));
    return [
      for (final r in data['items'] as List)
        (
          id: r['roomId'] as String,
          matchId: r['matchId'] as String,
          label: r['partnerContactLabel'] as String,
          last: r['lastMessage'] as String?,
          at: r['lastMessageAt'] == null
              ? null
              : DateTime.parse(r['lastMessageAt']).toLocal(),
          unread: r['unreadCount'] as int,
        ),
    ];
  }

  Future<void> safetyAction(String path, Map<String, Object> body) async {
    await _request(path, body: body);
  }

  Future<List<({String id, String label})>> blocks() async {
    final result = <({String id, String label})>[];
    String? cursor;
    do {
      final page = await _request('blocks', cursor: cursor);
      for (final row in page['items'] as List) {
        result.add((
          id: row['blockId'] as String,
          label: row['label'] as String,
        ));
      }
      cursor = page['nextCursor'] as String?;
    } while (cursor != null);
    return result;
  }

  static const storage = MethodChannel('sig/mock-session');
  static String? get demoPhone {
    if (!kDebugMode ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.macOS) {
      return null;
    }
    return switch (Platform.environment['SIG_CHAT_DEMO']) {
      'A' => '01000000002',
      'B' => '01000000003',
      _ => null,
    };
  }

  static const development =
      kDebugMode ||
      (kProfileMode && bool.fromEnvironment('SIG_DEVICE_TEST'));
  static bool get persistent =>
      demoPhone == null &&
      development &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> saveSession() async {
    if (persistent && _token != null) {
      await storage.invokeMethod<void>('write', _token);
      if (await storage.invokeMethod<String>('read') != _token) {
        throw StateError('Session storage verification failed');
      }
    }
  }

  Future<void> logout() async {
    if (persistent) await storage.invokeMethod<void>('delete');
    _token = null;
    _verificationToken = null;
  }

  Future<String?> restore() async {
    if (!persistent) return null;
    _token = await storage.invokeMethod<String>('read');
    if (_token == null) return null;
    try {
      return await currentPhone();
    } on SessionExpired {
      if (_token != null) await logout();
      rethrow;
    }
  }

  Future<AccountProfile> profile() async => AccountProfile.fromJson(
    await _request('users/me').timeout(const Duration(seconds: 10)),
  );

  Future<AccountProfile> rename(String name) async => AccountProfile.fromJson(
    await _request(
      'users/me/name',
      method: 'PATCH',
      body: {'name': name.trim()},
    ).timeout(const Duration(seconds: 10)),
  );

  Future<String> currentPhone() async {
    final me = await _request('users/me').timeout(const Duration(seconds: 10));
    return me['phoneNumber'] as String;
  }

  LocalSigApi({int? port})
    : _port =
          port ??
          (demoPhone == null
              ? (development
                    ? const int.fromEnvironment('SIG_PORT', defaultValue: 8081)
                    : 8081)
              : demoPort);
  static int get demoPort =>
      int.tryParse(Platform.environment['SIG_DEMO_PORT'] ?? '') ?? 8083;
  static const _host = development
      ? String.fromEnvironment('SIG_HOST', defaultValue: '127.0.0.1')
      : '127.0.0.1';
  final int _port;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  String? _token;
  String? _verificationToken;
  bool _closed = false;
  final _signals = StreamController<String>.broadcast();
  Stream<String> get signals => _signals.stream;
  String? viewingRoom;
  void close() {
    _closed = true;
    _client.close(force: true);
    _signals.close();
  }

  Future<void> listenForChat() async {
    while (!_closed && _token != null) {
      try {
        final request = await _client.getUrl(
          Uri.http('$_host:$_port', '/api/chat/events'),
        );
        request.followRedirects = false;
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
        request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
        final response = await request.close().timeout(
          const Duration(seconds: 10),
        );
        if (response.statusCode == 401) {
          if (!_closed) _signals.add('expired');
          return;
        }
        if (response.statusCode != 200) {
          await response.drain<void>();
          throw const HttpException('Event stream unavailable');
        }
        await for (final line
            in response
                .transform(utf8.decoder)
                .transform(const LineSplitter())
                .timeout(const Duration(seconds: 40))) {
          if (_closed || _token == null) return;
          if (!line.startsWith('data:')) continue;
          final signal = line.substring(5).trim();
          if (signal != 'ping') _signals.add(signal);
        }
      } catch (_) {
        // 연결이 복구되면 서버의 sync 이벤트로 누락된 메시지를 다시 확인한다.
      }
      if (_closed || _token == null) return;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  Future<NoticeBatch> notices({
    String? cursor,
    bool unreadOnly = false,
    int limit = 20,
  }) async {
    final page = await _request(
      'notifications',
      cursor: cursor,
      query: {'limit': '$limit', 'unreadOnly': '$unreadOnly'},
    ).timeout(const Duration(seconds: 10));
    return (
      items: [for (final n in page['items'] as List) Notice.fromJson(n)],
      cursor: page['nextCursor'] as String?,
      unread: page['unreadCount'] as int,
    );
  }

  Future<void> readNotice(String id) async {
    await _request(
      'notifications/read',
      body: {
        'notificationIds': [int.parse(id)],
      },
    ).timeout(const Duration(seconds: 10));
  }

  Future<Map<String, int>> unread() async {
    final counts = await _request(
      'rooms/unread',
    ).timeout(const Duration(seconds: 10));
    return counts.cast<String, int>();
  }

  Future<void> markRead(String room, String id) async {
    await _request(
      'rooms/$room/read',
      body: {'throughMessageId': int.parse(id)},
    ).timeout(const Duration(seconds: 10));
  }

  Future<Map<String, dynamic>> _request(
    String path, {
    String? method,
    Map<String, Object>? body,
    Map<String, String>? query,
    String? cursor,
  }) async {
    final uri = Uri.http('$_host:$_port', '/api/$path', {
      ...?query,
      'cursor': ?cursor,
    });
    final request = await _client.openUrl(
      method ?? (body == null ? 'GET' : 'POST'),
      uri,
    );
    request.followRedirects = false;
    final authenticated = !path.startsWith('auth/phone/');
    if (authenticated) {
      if (_token == null) throw SessionExpired();
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    }
    // 본문을 쓰는 순간 헤더가 확정되므로 인증 헤더부터 설정한다.
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    final text = await utf8.decoder.bind(response).join();
    if (path == 'auth/phone/signup' &&
        [401, 409].contains(response.statusCode)) {
      _verificationToken = null;
      throw '가입 인증이 만료됐거나 이미 처리됐어요. 뒤로 가서 다시 인증해 주세요.';
    }
    if (response.statusCode == 401 && authenticated) {
      await logout();
      throw SessionExpired();
    }
    if (response.statusCode >= 400 && text.startsWith('{')) {
      switch (jsonDecode(text)['code']) {
        case 'REGISTRATION_LOCKED':
          throw RegistrationLocked();
        case 'INVALID_CODE':
          throw '인증번호를 확인해 주세요.';
        case 'CODE_EXPIRED':
          throw '인증번호가 만료됐어요. 다시 요청해 주세요.';
      }
    }
    if (response.statusCode == 429) throw '30초 뒤 다시 시도해 주세요.';
    if (response.statusCode != 200) throw '요청 실패 (HTTP ${response.statusCode})';
    return jsonDecode(text) as Map<String, dynamic>;
  }

  Future<({List<Message> items, String? cursor})> messages(
    String room,
    String partner, {
    String? cursor,
  }) async {
    final data = await _request('rooms/$room/messages', cursor: cursor);
    return (
      items: [for (final row in data['items'] as List) _message(row, partner)],
      cursor: data['nextCursor']?.toString(),
    );
  }

  Message _message(Map<String, dynamic> row, String partner) => Message(
    id: row['messageId'].toString(),
    roomId: row['roomId'],
    senderName: row['isMine'] ? '나' : partner,
    content: row['content'],
    timestamp: DateTime.parse(row['createdAt']).toLocal(),
    isMe: row['isMine'],
    readByOther: row['readByOther'] == true,
  );

  Future<Message> sendMessage(String room, String key, String text) async {
    final result = await _request(
      'rooms/$room/messages',
      body: {'clientMessageId': key, 'content': text},
    );
    return _message(result, '');
  }

  Future<String> requestCode(String phone) async {
    final result = await _request('auth/phone/request', body: {'phone': phone});
    return result['challengeId'] as String;
  }

  Future<bool> verify(String challengeId, String code) async {
    final result = await _request(
      'auth/phone/verify',
      body: {'challengeId': challengeId, 'code': code},
    );
    _verificationToken = null;
    if (result['nextStep'] == 'SIGNUP_REQUIRED') {
      _verificationToken = result['verificationToken'] as String;
      return false;
    }
    if (result['nextStep'] != 'SIGNED_IN') throw '로그인에 실패했어요.';
    _token = result['accessToken'] as String;
    return true;
  }

  Future<void> signup(String name) async {
    final proof = _verificationToken;
    if (proof == null) throw '뒤로 가서 다시 인증해 주세요.';
    final result = await _request(
      'auth/phone/signup',
      body: {
        'verificationToken': proof,
        'name': name,
        'termsVersion': 'mock-v1',
        'privacyVersion': 'mock-v1',
      },
    );
    if (result['nextStep'] != 'SIGNED_IN') throw '다시 로그인해 주세요.';
    _verificationToken = null;
    _token = result['accessToken'] as String;
  }

  Future<List<SignalCard>> matchCards() async {
    final response = await _request('matches');
    return [
      for (final item in response['items'] as List) SignalCard.fromJson(item),
    ];
  }

  Future<void> revealMatch(String id) async {
    // 공개는 계정별로 한 번만 가능하므로 재시도에도 같은 키를 보낸다.
    await _request('matches/$id/reveal', body: {'requestId': 'reveal-$id'});
  }

  Future<void> cancelRegistration(String id, String requestId) async {
    final result = await _request(
      'registrations/$id/cancel',
      body: {'requestId': requestId},
    );
    if (result['success'] != true) throw '등록 취소를 확인하지 못했어요.';
  }

  Future<String> registerContact(
    String requestId,
    String label,
    String phone,
  ) async {
    final response = await _request(
      'registrations',
      body: {
        'requestId': requestId,
        'contacts': [
          {'clientItemId': 'contact-1', 'contactLabel': label, 'phone': phone},
        ],
      },
    );
    return (response['results'] as List).single['outcome'] as String;
  }

  Future<List<WaitingUser>> registrations() async {
    final users = <WaitingUser>[];
    String? cursor;
    do {
      if (_token == null) throw '뒤로 가서 다시 로그인해 주세요.';
      final page = await _request('registrations', cursor: cursor);
      for (final item in page['items'] as List) {
        users.add(
          WaitingUser(
            id: item['registrationId'].toString(),
            canCancel: item['canCancel'] == true,
            name: item['contactLabel'] ?? '이름 없음',
            phone: item['maskedPhone'],
            registeredAt: DateTime.parse(item['createdAt']),
          ),
        );
      }
      cursor = page['nextCursor'] as String?;
    } while (cursor != null);
    return users;
  }
}
