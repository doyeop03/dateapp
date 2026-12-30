enum CardState { hidden, revealed, restricted }

/// Q04의 비공개 카드에는 등록 ID, 상대 정보, 시각이 들어오지 않습니다.
class MatchItem {
  final String id;
  final CardState state;
  final String? partnerContactLabel;
  final DateTime? matchedAt;
  final String? roomId;
  const MatchItem({
    required this.id,
    required this.state,
    this.partnerContactLabel,
    this.matchedAt,
    this.roomId,
  });
  bool get canChat => state == CardState.revealed && roomId != null;
}
