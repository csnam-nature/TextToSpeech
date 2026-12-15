import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Azure·Gemini 키를 두는 곳. 키는 이 저장소에만 두고, 일반 설정(shared_preferences)이나
/// 소스에는 넣지 않습니다.
abstract class KeyStore {
  Future<String?> read(String name);
  Future<void> write(String name, String? value);
}

/// 휴대폰 보안 저장소: 안드로이드 Keystore로 암호화, 아이폰 Keychain.
class SecureKeyStore implements KeyStore {
  const SecureKeyStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String? value) =>
      value == null || value.isEmpty
      ? _storage.delete(key: name)
      : _storage.write(key: name, value: value);
}

/// 시험용. 메모리에만 둡니다.
class MemoryKeyStore implements KeyStore {
  MemoryKeyStore([Map<String, String>? values]) : values = {...?values};

  final Map<String, String> values;

  @override
  Future<String?> read(String name) async => values[name];

  @override
  Future<void> write(String name, String? value) async {
    if (value == null || value.isEmpty) {
      values.remove(name);
    } else {
      values[name] = value;
    }
  }
}
