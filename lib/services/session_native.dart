import 'package:flutter/services.dart';
import 'storage_service.dart';

class DeviceSession implements SessionStorage {
  static const _channel = MethodChannel('sig/mock-session');
  final _memory = MemorySession();
  @override
  Future<String?> read() async {
    try {
      return await _channel.invokeMethod<String>('read');
    } on MissingPluginException {
      return _memory.read();
    }
  }

  @override
  Future<void> write(String? session) async {
    try {
      await _channel.invokeMethod<void>('write', session);
    } on MissingPluginException {
      await _memory.write(session);
    }
  }
}
