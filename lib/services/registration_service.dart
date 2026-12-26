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
  Future<void> cancelRegistration(
    String registrationId, {
    required String requestId,
  });
}
