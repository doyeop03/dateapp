enum AccountState { incomplete, active, deletePending }

enum Eligibility { pending, verified, ineligible }

/// Q01은 소유 확인이 끝난 번호의 마스킹된 값만 화면에 보냅니다.
class UserProfile {
  final String id;
  final String? displayName;
  final String maskedPhone;
  final DateTime createdAt;
  final bool pushMatch, pushMessage;
  const UserProfile({
    required this.id,
    this.displayName,
    required this.maskedPhone,
    required this.createdAt,
    this.pushMatch = false,
    this.pushMessage = false,
  });
}

typedef ProfileState = ({
  AccountState state,
  Eligibility eligibilityState,
  UserProfile? profile,
});
