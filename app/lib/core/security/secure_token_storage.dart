import 'package:flutter/services.dart';

class SecureTokenStorage {
  const SecureTokenStorage();

  static const _channel = MethodChannel('ir.nimazare.shirazyar/secure_storage');

  Future<String?> read({required String key}) =>
      _channel.invokeMethod<String>('read', {'key': key});

  Future<void> write({required String key, required String value}) =>
      _channel.invokeMethod<void>('write', {'key': key, 'value': value});
}
