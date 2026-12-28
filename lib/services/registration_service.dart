import '../models/match_snapshot.dart';
import '../models/waiting_user.dart';

enum RegistrationOutcome {
  registered,
  duplicate,
  ownNumber,
  invalidNumber,
  notAllowed,
}

class RegistrationInput {
  final String phoneNumber, label, clientItemId;
  const RegistrationInput(
    this.phoneNumber, {
    required this.label,
    this.clientItemId = '',
  });
}

typedef RegistrationResult = ({
  String clientItemId,
  RegistrationOutcome outcome,
  String? registrationId,
});

abstract interface class RegistrationService {
  Future<Page<WaitingUser>> listMyRegistrations({
    int limit = 20,
    String? cursor,
  });
  Future<List<RegistrationResult>> registerContacts(
    List<RegistrationInput> contacts, {
    required String requestId,
  });

  /// M04는 매칭 전까지만 허용합니다. 매칭이 먼저 성사되면 ApiError.conflict입니다.
  Future<void> cancelRegistration(
    String registrationId, {
    required String requestId,
  });
}
