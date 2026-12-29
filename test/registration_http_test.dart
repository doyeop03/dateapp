import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/services/local_sig_api.dart';

void main() {
  test('등록 POST에 JWT와 한글 JSON이 함께 전달된다', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final api = LocalSigApi(port: server.port);
    addTearDown(() async {
      api.close();
      await server.close(force: true);
    });
    String? auth;
    String? label;
    server.listen((req) async {
      final data = jsonDecode(await utf8.decoder.bind(req).join());
      if (req.uri.path == '/api/auth/phone/verify') {
        req.response.write(
          '{"nextStep":"SIGNED_IN","accessToken":"test-only"}',
        );
      } else if (req.uri.path == '/api/users/me/name') {
        expect(req.method, 'PATCH');
        expect(
          req.headers.value(HttpHeaders.authorizationHeader),
          'Bearer test-only',
        );
        expect(data, {'name': '상우'});
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'name': '상우',
            'phoneNumber': '01000000002',
            'consentedAt': '2026-12-28T00:00:00Z',
          }),
        );
      } else if (req.uri.path == '/api/registrations/3/cancel') {
        expect(req.method, 'POST');
        expect(data, {'requestId': 'cancel-test'});
        expect(
          req.headers.value(HttpHeaders.authorizationHeader),
          'Bearer test-only',
        );
        req.response.write('{"success":true}');
      } else {
        auth = req.headers.value(HttpHeaders.authorizationHeader);
        label = data['contacts'][0]['contactLabel'];
        req.response.write('{"results":[{"outcome":"ACCEPTED"}]}');
      }
      await req.response.close();
    });
    await api.verify('test', '123456');
    expect(
      await api
          .registerContact('request', '상우', '01000000003')
          .timeout(const Duration(seconds: 3)),
      'ACCEPTED',
    );
    expect(auth, 'Bearer test-only');
    expect(label, '상우');
    await api.cancelRegistration('3', 'cancel-test');
    final profile = await api.rename(' 상우 ');
    expect(profile.name, '상우');
    expect(profile.dateLabel, startsWith('약관 동의일'));
    expect(profile.maskedPhone, '010-****-0002');
  });
}
