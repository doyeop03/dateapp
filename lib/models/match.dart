enum MatchStatus { waiting, matched }

class MatchModel {
  final String id;
  final String userId;
  final String targetPhone;
  final String targetName;
  final MatchStatus status;
  final DateTime createdAt;

  MatchModel({
    required this.id,
    required this.userId,
    required this.targetPhone,
    required this.targetName,
    required this.status,
    required this.createdAt,
  });
}
