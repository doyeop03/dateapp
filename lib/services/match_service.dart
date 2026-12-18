import 'package:flutter/foundation.dart';
import '../models/match_item.dart';
import '../models/waiting_user.dart';

class MatchService {
  static final instance = MatchService._internal();
  MatchService._internal();

  final matchesNotifier = ValueNotifier<List<MatchItem>>([]);
  final waitingUsersNotifier = ValueNotifier<List<WaitingUser>>([]);

  int _nextId = 0;

  static String phoneKey(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (phone.trimLeft().startsWith('+82') && digits.startsWith('82')) {
      return '0${digits.substring(2).replaceFirst(RegExp(r"^0"), "")}';
    }
    return digits;
  }

  // Local selections are never evidence of reciprocal registration.
  int addLocalContacts(Iterable<Map<String, String>> contacts) {
    final previous = waitingUsersNotifier.value;
    final known = previous.map((u) => phoneKey(u.phone)).toSet();
    final added = <WaitingUser>[];
    for (final contact in contacts) {
      final phone = contact['phone']!;
      final key = phoneKey(phone);
      if (key.isEmpty || !known.add(key)) continue;
      added.add(
        WaitingUser(
          id: 'local_${_nextId++}',
          name: contact['name']!,
          phone: phone,
          registeredAt: DateTime.now(),
        ),
      );
    }
    if (added.isNotEmpty) waitingUsersNotifier.value = [...added, ...previous];
    return added.length;
  }

  Future<void> removeWaitingUser(String id) async {
    waitingUsersNotifier.value = waitingUsersNotifier.value
        .where((u) => u.id != id)
        .toList();
  }

  void clear() {
    waitingUsersNotifier.value = [];
    matchesNotifier.value = [];
  }
}
