import 'package:web/web.dart' as web;
import 'storage_service.dart';

/// 브라우저에는 가상 계정의 세션만 보존합니다.
class DeviceSession implements SessionStorage {
  static const _key = 'sig.mock.session.v02';
  @override
  Future<String?> read() async => web.window.localStorage.getItem(_key);
  @override
  Future<void> write(String? session) async {
    if (session == null) {
      web.window.localStorage.removeItem(_key);
    } else {
      web.window.localStorage.setItem(_key, session);
    }
  }
}
