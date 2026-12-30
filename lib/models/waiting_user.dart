/// Q03에는 상대 가입 여부나 매칭 여부를 포함하지 않습니다.
class WaitingUser {
  final String id, name, phone;
  final DateTime registeredAt;
  const WaitingUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.registeredAt,
  });
}
