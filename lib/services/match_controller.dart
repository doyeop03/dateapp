import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/match_snapshot.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';
import 'match_service.dart';
import 'mock_auth_backend.dart';

/// 한 로그인 세션의 화면 상태와 조회를 조정합니다. 계정 전환 시 구독과 기존 데이터를 폐기합니다.
class MatchController {
  MatchController(this.api);
  static late MatchController instance;
  final SigBackend api;
  final snapshot = ValueNotifier(const MatchSnapshot());
  final loadState = ValueNotifier<({bool loading, bool failed})>((
    loading: false,
    failed: false,
  ));
  final profile = ValueNotifier<ProfileState?>(null);
  final startup = ValueNotifier<({bool checking, bool failed})>((
    checking: true,
    failed: false,
  ));
  bool get active =>
      profile.value?.state == AccountState.active &&
      profile.value?.eligibilityState == Eligibility.verified;
  bool get hasTestTools => kDebugMode && api is MockMatchService;
  String? get accountId => profile.value?.profile?.id;
  final _random = Random();
  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_random.nextInt(1 << 30)}';
  final _seen = <String>{};
  int _generation = 0, _query = 0;
  int get generation => _generation;
  StreamSubscription<StateHint>? _subscription;
  Timer? _refreshTimer;
  static const deviceId = 'sig-mock-device';
  static const _platform = MethodChannel('sig/mock-session');
  static const batchSize = 50;

  Future<void> restore() async {
    startup.value = (checking: true, failed: false);
    try {
      if (await api.restoreSession()) {
        await loadProfile();
      } else {
        _clear();
      }
      startup.value = (checking: false, failed: false);
    } catch (error) {
      if (error == ApiError.unauthenticated) {
        _clear();
        startup.value = (checking: false, failed: false);
      } else {
        startup.value = (checking: false, failed: true);
      }
    }
  }

  Future<void> verify(String challengeId, String code) async {
    await api.verifyPhoneCode(challengeId: challengeId, code: code);
    try {
      await loadProfile();
    } catch (e) {
      if (e == ApiError.unauthenticated) {
        await handleError(e);
        rethrow;
      }
      startup.value = (checking: false, failed: true);
    }
  }

  Future<void> loadProfile() async {
    final epoch = _generation;
    final next = await api.getMyProfile();
    if (epoch != _generation) return;
    if (next.profile?.id != accountId ||
        !active ||
        next.eligibilityState != Eligibility.verified ||
        next.state != AccountState.active) {
      _clear();
    }
    profile.value = next;
    if (!active) return;
    _subscription ??= api.onMyStateChanged().listen(
      _onHint,
      onError: (_) => _scheduleRefresh(),
    );
    await refresh();
    try {
      await syncPush();
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    } on ApiError catch (e) {
      if (epoch == _generation && e == ApiError.unauthenticated) {
        await handleError(e);
      }
    }
  }

  /// 구독은 화면에 직접 삽입하지 않고 최신 사용자별 조회를 유도합니다.
  void _onHint(StateHint event) {
    if (!_seen.add(event.eventId)) return;
    if (_seen.length > 512) _seen.remove(_seen.first);
    _scheduleRefresh();
  }

  void _scheduleRefresh() {
    _refreshTimer ??= Timer(const Duration(milliseconds: 80), () {
      _refreshTimer = null;
      unawaited(refresh());
    });
  }

  void _clear() {
    _generation++;
    _query++;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _seen.clear();
    profile.value = null;
    snapshot.value = const MatchSnapshot();
    loadState.value = (loading: false, failed: false);
    _retryKeys.clear();
  }

  Future<void> logout() async {
    try {
      if (active) await api.removePushDevice(deviceId);
    } finally {
      try {
        await api.signOut();
      } finally {
        _clear();
      }
    }
  }

  Future<void> handleError(Object error) async {
    if (error == ApiError.unauthenticated) {
      _clear();
      await api.signOut();
    } else if (error == ApiError.ineligible ||
        error == ApiError.profileRequired) {
      _clear();
      await loadProfile();
    } else if (error == ApiError.notFound ||
        error == ApiError.conflict ||
        error == ApiError.chatUnavailable) {
      await refresh();
    }
  }

  /// 목록마다 커서가 끝날 때까지 조회합니다. 개인 대기 명단에는 누적 제한이 없습니다.
  Future<List<T>> _all<T>(
    Future<Page<T>> Function(String? cursor) fetch,
    int epoch,
  ) async {
    final items = <T>[];
    String? cursor;
    do {
      if (epoch != _generation) throw ApiError.unauthenticated;
      final page = await fetch(cursor);
      items.addAll(page.items);
      cursor = page.nextCursor;
    } while (cursor != null);
    return List.unmodifiable(items);
  }

  Future<void> refresh() async {
    if (!active) return;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    final epoch = _generation, query = ++_query;
    loadState.value = (loading: true, failed: false);
    try {
      final summary = await api.getHomeSummary();
      final waiting = await _all(
        (c) => api.listMyRegistrations(cursor: c),
        epoch,
      );
      final matches = await _all((c) => api.listMyMatches(cursor: c), epoch);
      final notifications = await _all(
        (c) => api.listMyNotifications(cursor: c),
        epoch,
      );
      final rooms = await _all((c) => api.listMyChatRooms(cursor: c), epoch);
      final blocks = await _all((c) => api.listMyBlocks(cursor: c), epoch);

      if (query != _query) return;
      snapshot.value = MatchSnapshot(
        summary: summary,
        waiting: waiting,
        matches: matches,
        notifications: notifications,
        rooms: rooms,
        blocks: blocks,
      );
      loadState.value = (loading: false, failed: false);
    } catch (error) {
      if (query != _query) return;
      final cause = error;
      loadState.value = (loading: false, failed: true);
      if (cause is ApiError &&
          [
            ApiError.unauthenticated,
            ApiError.profileRequired,
            ApiError.ineligible,
          ].contains(cause)) {
        await handleError(cause);
      }
    }
  }

  Future<void> resume() async {
    if (api case MockMatchService mock) mock.background = false;
    if (profile.value == null) return;
    try {
      await loadProfile();
    } catch (error) {
      if (error == ApiError.unauthenticated) {
        await handleError(error);
      } else {
        loadState.value = (loading: false, failed: true);
      }
    }
  }

  /// 같은 시도는 응답이 확정될 때까지 같은 키를 사용합니다.
  final _retryKeys = <Object, String>{};
  Future<T> write<T>(
    Object intent,
    Future<T> Function(String id) command,
  ) async {
    final epoch = _generation;
    final key = _retryKeys.putIfAbsent(intent, newId);
    try {
      final result = await command(key);
      if (epoch != _generation) throw ApiError.unauthenticated;
      _retryKeys.remove(intent);
      await refresh();
      if (epoch != _generation) throw ApiError.unauthenticated;
      return result;
    } catch (error) {
      if (epoch == _generation) {
        if (error is ApiError &&
            error != ApiError.serviceUnavailable &&
            error != ApiError.internalError) {
          _retryKeys.remove(intent);
        }
        await handleError(error);
      }
      rethrow;
    }
  }

  Future<List<RegistrationOutcome>> register(
    List<RegistrationInput> contacts,
  ) async {
    final outcomes = <RegistrationOutcome>[];
    final epoch = _generation;
    for (int start = 0; start < contacts.length; start += batchSize) {
      if (epoch != _generation) throw ApiError.unauthenticated;
      final batch = contacts.sublist(
        start,
        min(start + batchSize, contacts.length),
      );
      final input = [
        for (final (i, c) in batch.indexed)
          RegistrationInput(
            c.phoneNumber,
            label: c.label,
            clientItemId: c.clientItemId.isEmpty ? 'item_$i' : c.clientItemId,
          ),
      ];
      final key = (
        'register',
        jsonEncode([
          for (final c in input) [c.phoneNumber, c.label, c.clientItemId],
        ]),
      );
      final results = await write(
        key,
        (id) => api.registerContacts(input, requestId: id),
      );
      final byId = {
        for (final result in results) result.clientItemId: result.outcome,
      };
      outcomes.addAll([
        for (final c in input)
          byId[c.clientItemId] ?? RegistrationOutcome.notAllowed,
      ]);
    }
    return outcomes;
  }

  Future<void> cancel(String id) => write((
    'cancel',
    id,
  ), (key) => api.cancelRegistration(id, requestId: key));
  Future<void> reveal(String id) => write<void>(('reveal', id), (key) async {
    await api.revealMatch(id, requestId: key);
  });
  Future<void> readNotification(String id) =>
      write<void>(('read', id), (_) async {
        await api.markNotificationsRead([id]);
      });
  Future<void> updateProfile({String? name, bool? match, bool? message}) async {
    final epoch = _generation;
    final updated = await api.updateMyProfile(
      displayName: name,
      pushMatch: match,
      pushMessage: message,
    );
    if (epoch != _generation) return;
    profile.value = (
      state: AccountState.active,
      eligibilityState: Eligibility.verified,
      profile: updated,
    );
    if (!updated.pushMatch && !updated.pushMessage) await syncPush();
  }

  /// 개발 빌드의 모의 토큰만 사용합니다. 실제 토큰 발급과 장치 식별은 어댑터에서 처리합니다.
  Future<void> syncPush({bool ask = false}) async {
    final user = profile.value?.profile;
    if (user == null ||
        kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return;
    }
    if (!ask && !user.pushMatch && !user.pushMessage) {
      await api.removePushDevice(deviceId);
      return;
    }
    final epoch = _generation;
    final granted =
        await _platform.invokeMethod<bool>(ask ? 'push' : 'pushStatus') ??
        false;
    if (epoch != _generation) return;
    if (!granted) {
      await api.removePushDevice(deviceId);
      if (ask) throw const PushPermissionDenied();
      return;
    }
    await api.upsertPushDevice(
      deviceId: deviceId,
      token: 'mock-token-$deviceId',
      platform: defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID',
    );
  }

  Future<void> switchTestAccount(String number) async {
    if (!hasTestTools) throw ApiError.forbidden;
    await logout();
    await (api as MockMatchService).useFixture(number);
    await loadProfile();
  }

  Future<void> runTest(
    Future<void> Function(MockMatchService backend) command,
  ) async {
    if (!hasTestTools) throw ApiError.forbidden;
    await command(api as MockMatchService);
    await refresh();
  }
}
