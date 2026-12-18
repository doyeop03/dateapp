import 'package:flutter_test/flutter_test.dart';
import 'package:my_test_app/services/auth_service.dart';
import 'package:my_test_app/services/chat_service.dart';
import 'package:my_test_app/services/match_service.dart';

void main() {
  test(
    'Local selections deduplicate without creating matches or chats',
    () async {
      final auth = AuthService.instance;
      final service = MatchService.instance;
      auth.startGuestSession();
      expect(auth.currentUser!.phoneNumber, isEmpty);
      expect(
        service.addLocalContacts([
          {'name': 'A', 'phone': '+82 10 1234 5678'},
          {'name': 'B', 'phone': '010-1234-5678'},
          {'name': 'C', 'phone': '010 2222 3333'},
        ]),
        2,
      );
      expect(service.waitingUsersNotifier.value, hasLength(2));
      expect(service.matchesNotifier.value, isEmpty);
      expect(ChatService.instance.chatRoomsNotifier.value, isEmpty);
      await auth.logout();
      expect(service.waitingUsersNotifier.value, isEmpty);
      expect(auth.currentUser, isNull);
    },
  );
}
