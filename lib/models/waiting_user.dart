// 대기중 유저 데이터 모델
class WaitingUser {
  final String id;
  final String name;
  final String phone;
  final DateTime registeredAt;
  final bool isMatched;
  final bool canCancel;

  const WaitingUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.registeredAt,
    this.isMatched = false,
    this.canCancel = false,
  });
}
