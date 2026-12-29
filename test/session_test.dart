import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/services/local_sig_api.dart';

class TestApi extends LocalSigApi {
  Object? failure;
  @override
  Future<String> currentPhone() async {
    if (failure != null) throw failure!;
    return '01000000002';
  }
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late TestApi api;
  String? stored;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    stored = 'fake';
    api = TestApi();
    messenger.setMockMethodCallHandler(LocalSigApi.storage, (call) async {
      switch (call.method) {
        case 'read':
          return stored;
        case 'delete':
          stored = null;
        case 'write':
          stored = call.arguments as String;
      }
      return null;
    });
  });
  tearDown(() {
    api.close();
    messenger.setMockMethodCallHandler(LocalSigApi.storage, null);
    debugDefaultTargetPlatformOverride = null;
  });
  test('restore, save and logout', () async {
    expect(await api.restore(), '01000000002');
    stored = null;
    await api.saveSession();
    expect(stored, 'fake');
    await api.logout();
    expect(stored, isNull);
    expect(await api.restore(), isNull);
  });
  test('expired session is removed', () async {
    api.failure = SessionExpired();
    await expectLater(api.restore(), throwsA(isA<SessionExpired>()));
    expect(stored, isNull);
  });
  test('offline keeps session', () async {
    api.failure = Exception();
    await expectLater(api.restore(), throwsException);
    expect(stored, 'fake');
  });
}
