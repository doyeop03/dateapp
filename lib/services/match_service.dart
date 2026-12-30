import '../models/match_item.dart';
import '../models/match_snapshot.dart';
import 'auth_service.dart';
import 'chat_service.dart';
import 'notification_service.dart';
import 'registration_service.dart';
export 'registration_service.dart';

/// 서버 어댑터가 구현할 매칭·안전 API입니다. 사용자 ID는 요청에 넣지 않습니다.
abstract interface class MatchService
    implements RegistrationService, NotificationService, ChatService {
  Future<HomeSummary> getHomeSummary();
  Future<Page<MatchItem>> listMyMatches({int limit = 20, String? cursor});
  Future<MatchItem> revealMatch(String matchId, {required String requestId});
  Future<Page<BlockItem>> listMyBlocks({int limit = 20, String? cursor});
  Future<String> blockContact(String phone, {required String requestId});
  Future<String> blockMatch(String matchId, {required String requestId});
  Future<String> reportMatch(
    String matchId, {
    required String reasonCode,
    String? details,
    List<String> messageIds = const [],
    required String requestId,
  });
  Future<void> unblockContact(String blockId, {required String requestId});
  Stream<StateHint> onMyStateChanged();
}

abstract interface class SigBackend implements AuthService, MatchService {}
