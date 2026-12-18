// 매칭 성공 데이터 모델
class MatchItem {
  final String id;
  final String targetName;
  final String targetPhone;
  final String? targetProfileImage;
  final String date;
  final DateTime matchedAt;

  const MatchItem({
    required this.id,
    required this.targetName,
    required this.targetPhone,
    this.targetProfileImage,
    required this.date,
    required this.matchedAt,
  });
}
