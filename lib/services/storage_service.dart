/// 개발용 세션 복원에만 사용하는 저장소입니다.
abstract interface class SessionStorage {
  Future<String?> read();
  Future<void> write(String? session);
}

class MemorySession implements SessionStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? session) async {
    value = session;
  }
}
