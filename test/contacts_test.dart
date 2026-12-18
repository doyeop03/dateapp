import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/screens/register/register_by_phone_screen.dart';

void main() {
  for (final mode in ['denied', 'empty', 'limited', 'full']) {
    testWidgets('iOS contacts: $mode', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      const channel = MethodChannel('sig/contacts');
      final messenger = tester.binding.defaultBinaryMessenger;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(channel, null);
      });
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'load');
        if (mode == 'denied') throw PlatformException(code: mode);
        return {
          'limited': mode == 'limited',
          'contacts': [
            if (mode != 'empty') {'name': 'Test', 'phone': '123-456'},
          ],
        };
      });
      await tester.pumpWidget(const MaterialApp(home: RegisterByPhoneScreen()));
      await tester.pumpAndSettle();
      expect(find.text('연락처 권한 설정'),
          ['limited', 'denied'].contains(mode) ? findsOneWidget : findsNothing);
      if (mode == 'empty') expect(find.textContaining('없어요'), findsOneWidget);
      if (mode == 'full' || mode == 'limited') {
        expect(find.text('Test'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '999');
        await tester.pump();
        expect(find.text('Test'), findsNothing);
        await tester.enterText(find.byType(TextField), '345');
        await tester.pump();
        expect(find.text('Test'), findsOneWidget);
      }
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
