import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import '../core/phone_number.dart';

import '../models/user_profile.dart';
import 'auth_backend.dart';
import 'storage_service.dart';
import 'match_service.dart';
import '../models/chat_room.dart';
import '../models/match_item.dart';
import '../models/match_snapshot.dart';
import '../models/message.dart';
import '../models/notification_item.dart';
import '../models/waiting_user.dart';
part 'mock_match_service.dart';

class _Account {
  _Account(this.id, this.phone);
  final String id;
  String phone;
  String? name;
  bool pushMatch = false, pushMessage = false;
  DateTime? joined, agreedAt;
  String? terms, privacy;
  Eligibility eligibility = Eligibility.pending;
  bool deleting = false;

  final devices = <String, ({String platform, String token})>{};
  final requests = <String, ({String input, Object? result})>{};
  bool get active =>
      joined != null && !deleting && eligibility == Eligibility.verified;
  UserProfile get profile => UserProfile(
    id: id,
    displayName: name,
    maskedPhone: maskedPhone(phone),
    createdAt: joined!,
    pushMatch: pushMatch,
    pushMessage: pushMessage,
  );
}

/// 디버그에서만 실행하는 가상 SMS 인증과 계정 저장소입니다.
abstract class MockAuthBackend implements AuthBackend {
  MockAuthBackend({
    this.latency = const Duration(milliseconds: 80),
    SessionStorage? storage,
    DateTime Function()? clock,
  }) : storage = storage ?? MemorySession(),
       clock = clock ?? DateTime.now {
    if (!kDebugMode) throw UnsupportedError('debug only');
    for (final entry in fixtures.entries) {
      final account = _Account(_id(), entry.value)
        ..name = entry.key
        ..joined = now
        ..agreedAt = now
        ..eligibility = Eligibility.verified
        ..terms = 'mock-v0.2'
        ..privacy = 'mock-v0.2';
      _accounts[entry.value] = account;
    }
  }
  static const fixtures = {
    'A': '+821000000001',
    'B': '+821000000002',
    'C': '+821000000003',
  };
  static const _code = '123456';
  final SessionStorage storage;
  final Duration latency;
  final DateTime Function() clock;
  DateTime get now => clock().toUtc();
  final _random = Random();
  String _id() => List.generate(
    4,
    (_) => _random.nextInt(1 << 30).toRadixString(36),
  ).join();

  /// 가입 시각과 각 필수 약관 버전의 동의를 함께 기록합니다.
  final _accounts = <String, _Account>{};
  final _budget = <String, List<DateTime>>{};
  _Account? _current;
  DateTime? _expires, _confirmed;
  ({String id, String phone, DateTime expiresAt, DateTime resendAt})?
  _challenge;
  bool _reauthorized = false;
  int _generation = 0;
  bool failNextLoad = false;

  /// Mock은 허구 번호만 허용합니다. 인증번호를 실제 발송하지 않습니다.
  bool _virtual(String number) => RegExp(
    r'^(\+82100000\d{4}|\+120255501\d{2}|\+447700900\d{3})$',
  ).hasMatch(number);

  Future<void> _delay() async {
    if (latency != Duration.zero) await Future<void>.delayed(latency);
  }

  void _limit(String key, int max) {
    final times = _budget.putIfAbsent(key, () => []);
    times.removeWhere(
      (time) => !time.add(const Duration(minutes: 1)).isAfter(now),
    );
    if (times.length >= max) {
      throw RetryAfter(
        times.first.add(const Duration(minutes: 1)).difference(now).inSeconds +
            1,
      );
    }
    times.add(now);
  }

  @override
  Future<PhoneVerification> requestPhoneCode(String phone) async {
    final normalized = normalizePhone(phone);
    if (normalized == null || !_virtual(normalized)) {
      throw ApiError.invalidInput;
    }
    final current = _current;
    if (current != null && _signed.phone != normalized) {
      throw ApiError.forbidden;
    }
    final last = _challenge;
    if (last != null &&
        last.phone == normalized &&
        last.resendAt.isAfter(now)) {
      throw RetryAfter(last.resendAt.difference(now).inSeconds + 1);
    }
    _limit('sms', 10);
    final id = _id();
    _challenge = (
      id: id,
      phone: normalized,
      expiresAt: now.add(const Duration(minutes: 3)),
      resendAt: now.add(const Duration(seconds: 10)),
    );
    await _delay();
    return PhoneVerification(
      challengeId: id,
      resendAfterSeconds: 10,
      testCode: _code,
    );
  }

  @override
  Future<void> verifyPhoneCode({
    required String challengeId,
    required String code,
  }) async {
    final generation = _generation;
    await _delay();
    final challenge = _challenge;
    if (generation != _generation ||
        challenge == null ||
        challenge.id != challengeId ||
        !now.isBefore(challenge.expiresAt)) {
      throw ApiError.codeExpired;
    }
    _limit('otp', 20);
    if (code != _code) throw ApiError.invalidCode;
    _challenge = null;
    final existing = _current;
    if (existing != null && _signed.phone != challenge.phone) {
      throw ApiError.forbidden;
    }
    _current = _accounts.putIfAbsent(
      challenge.phone,
      () => _Account(_id(), challenge.phone),
    );
    if (existing == null) {
      _generation++;
    }
    _reauthorized = existing != null;
    _confirmed = now;
    _expires = now.add(const Duration(hours: 12));
    await _save();
  }

  Future<void> _save() async {
    final a = _current;
    if (a == null || a.deleting) return storage.write(null);
    await storage.write(
      jsonEncode({
        'id': a.id,
        'phone': a.phone,
        'name': a.name,
        'joined': a.joined?.toIso8601String(),
        'agreedAt': a.agreedAt?.toIso8601String(),
        'expires': _expires!.toIso8601String(),
        'match': a.pushMatch,
        'message': a.pushMessage,
        'eligibility': a.eligibility.name,
        'terms': a.terms,
        'privacy': a.privacy,
      }),
    );
  }

  @override
  Future<bool> restoreSession() async {
    final data = await storage.read();
    if (data == null) return false;
    try {
      final json = jsonDecode(data) as Map<String, dynamic>;
      final phone = json['phone'] as String;
      final expires = DateTime.parse(json['expires']);
      if (!expires.isAfter(now) || !_virtual(phone)) {
        throw const FormatException();
      }
      final account = _Account(json['id'], phone)
        ..joined = DateTime.tryParse(json['joined'] ?? '')
        ..agreedAt = DateTime.tryParse(json['agreedAt'] ?? '')
        ..name = json['name']
        ..pushMatch = json['match']
        ..pushMessage = json['message']
        ..terms = json['terms']
        ..privacy = json['privacy']
        ..eligibility = Eligibility.values.byName(json['eligibility']);
      final saved = _accounts[phone];
      if (saved != null && saved.deleting) throw const FormatException();
      if (saved != null &&
          saved.id != account.id &&
          !fixtures.containsValue(phone)) {
        throw const FormatException();
      }
      _current = saved?.id == account.id ? saved : (_accounts[phone] = account);
      _expires = expires;
      _generation++;
      _confirmed = null;
      _reauthorized = false;
      return true;
    } catch (_) {
      await signOut();
      return false;
    }
  }

  @override
  Future<void> signOut() async {
    _generation++;
    _current = null;
    _expires = null;
    _challenge = null;
    _confirmed = null;
    _reauthorized = false;
    await storage.write(null);
  }

  _Account get _signed {
    if (_current == null || _expires == null || !now.isBefore(_expires!)) {
      throw ApiError.unauthenticated;
    }
    return _current!;
  }

  _Account get _active {
    final a = _signed;
    if (a.joined == null) throw ApiError.profileRequired;
    if (!a.active) throw ApiError.ineligible;
    return a;
  }

  @override
  Future<ProfileState> getMyProfile() async {
    final a = _signed;
    if (failNextLoad) {
      failNextLoad = false;
      throw ApiError.serviceUnavailable;
    }
    return (
      state: a.deleting
          ? AccountState.deletePending
          : a.joined == null
          ? AccountState.incomplete
          : AccountState.active,
      eligibilityState: a.eligibility,
      profile: a.joined == null || a.deleting ? null : a.profile,
    );
  }

  /// 지연이 끝난 후 세션을 재확인하고, 상태 변경과 재시도 이력을 한 번에 기록합니다.
  Future<T> _write<T>(
    String op,
    String key,
    Object? input,
    T Function(_Account) body, {
    bool limited = false,
  }) async {
    final epoch = _generation;
    await _delay();
    if (epoch != _generation) throw ApiError.unauthenticated;
    final a = limited ? _signed : _active;
    if (key.trim().isEmpty) throw ApiError.invalidInput;
    final request = '$op:$key';
    final signature = jsonEncode(input);
    final previous = a.requests[request];
    if (previous != null) {
      if (previous.input != signature) throw ApiError.conflict;
      return previous.result as T;
    }
    _limit('${a.id}:$op', op == 'register' ? 60 : 120);
    final result = body(a);
    a.requests[request] = (input: signature, result: result);
    return result;
  }

  String? _name(String? input) {
    final name = input?.trim() ?? '';
    if (name.characters.length > 50) throw ApiError.invalidInput;
    return name.isEmpty ? null : name;
  }

  @override
  Future<UserProfile> createMyProfile({
    String? displayName,
    required String termsVersion,
    required String privacyVersion,
    required String requestId,
  }) async {
    final profile = await _write(
      'profile',
      requestId,
      [displayName, termsVersion, privacyVersion],
      (a) {
        if (termsVersion.trim().isEmpty || privacyVersion.trim().isEmpty) {
          throw ApiError.invalidInput;
        }
        if (a.joined != null || a.deleting) throw ApiError.conflict;
        a.name = _name(displayName);
        a.agreedAt = now;
        a.terms = termsVersion;
        a.privacy = privacyVersion;
        a.joined = now;
        return a.profile;
      },
      limited: true,
    );
    await _save();
    return profile;
  }

  @override
  Future<UserProfile> updateMyProfile({
    String? displayName,
    bool? pushMatch,
    bool? pushMessage,
  }) async {
    final account = _active;
    if (displayName != null) account.name = _name(displayName);
    if (pushMatch != null) account.pushMatch = pushMatch;
    if (pushMessage != null) account.pushMessage = pushMessage;
    await _save();
    return account.profile;
  }

  @override
  Future<void> upsertPushDevice({
    required String deviceId,
    required String token,
    required String platform,
  }) async {
    if (!['ANDROID', 'IOS'].contains(platform) ||
        deviceId.isEmpty ||
        token.isEmpty) {
      throw ApiError.invalidInput;
    }
    final user = _active;
    for (final account in _accounts.values) {
      account.devices.remove(deviceId);
    }
    user.devices[deviceId] = (platform: platform, token: token);
  }

  @override
  Future<void> removePushDevice(String deviceId) async {
    _signed.devices.remove(deviceId);
  }

  @override
  Future<String> requestAccountDeletion({required String requestId}) async {
    final result = await _write('delete', requestId, null, (a) {
      if (!_reauthorized ||
          _confirmed == null ||
          now.difference(_confirmed!) >= const Duration(minutes: 3)) {
        throw ApiError.forbidden;
      }
      a.deleting = true;
      a.devices.clear();
      a.name = null;
      a.requests.clear();
      _onDelete(a);
      return 'ACCEPTED';
    }, limited: true);
    await _save();
    return result;
  }

  void _onDelete(_Account account);
  Future<void> setMockEligibility(Eligibility value) async {
    if (!kDebugMode) throw ApiError.forbidden;
    final a = _signed;
    if (a.joined == null || a.deleting) throw ApiError.forbidden;
    a.eligibility = value;
    await _save();
  }

  Future<void> useFixture(String phone) async {
    if (!kDebugMode || !fixtures.containsValue(phone)) throw ApiError.forbidden;
    await signOut();
    final check = await requestPhoneCode(phone);
    await verifyPhoneCode(
      challengeId: check.challengeId,
      code: check.testCode!,
    );
  }
}
