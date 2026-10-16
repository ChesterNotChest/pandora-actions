import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../errors/app_failure.dart';
import '../runtime/client_endpoint.dart';
import 'auth_session.dart';

/// 最底层键值存储端口。
///
/// 隔离 `flutter_secure_storage` 插件，使会话持久化逻辑可在无插件的
/// 单元测试中验证。
abstract interface class SecureKeyValueStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// 生产实现：系统安全存储（Android Keystore / iOS Keychain / Web 加密存储）。
class FlutterSecureKeyValueStore implements SecureKeyValueStore {
  const FlutterSecureKeyValueStore({
    this.storage = const FlutterSecureStorage(),
  });

  final FlutterSecureStorage storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await storage.read(key: key);
    } on Object catch (error, stackTrace) {
      throw AppFailure.storage(
        message: '无法读取本机安全存储，登录状态不可用。',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await storage.write(key: key, value: value);
    } on Object catch (error, stackTrace) {
      throw AppFailure.storage(
        message: '无法写入本机安全存储，登录状态无法保存。',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await storage.delete(key: key);
    } on Object catch (error, stackTrace) {
      throw AppFailure.storage(
        message: '无法清除本机安全存储中的登录状态。',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }
}

/// 会话持久化端口。按入口隔离，管理端的清理不影响员工端。
abstract interface class SessionStore {
  Future<AuthSession?> read(ClientEndpoint endpoint);

  Future<void> write(ClientEndpoint endpoint, AuthSession session);

  Future<void> clear(ClientEndpoint endpoint);
}

/// 生产实现：凭据只写入安全存储，绝不写入日志或界面。
class SecureSessionStore implements SessionStore {
  const SecureSessionStore({
    this.keyValueStore = const FlutterSecureKeyValueStore(),
    this.keyPrefix = defaultKeyPrefix,
  });

  static const String defaultKeyPrefix = 'pandora.auth.session';

  final SecureKeyValueStore keyValueStore;
  final String keyPrefix;

  /// 存储键按端隔离：`pandora.auth.session.field` / `.admin`。
  static String storageKeyFor(
    ClientEndpoint endpoint, {
    String keyPrefix = defaultKeyPrefix,
  }) =>
      '$keyPrefix.${endpoint.storageNamespace}';

  String _keyOf(ClientEndpoint endpoint) =>
      storageKeyFor(endpoint, keyPrefix: keyPrefix);

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) async {
    final raw = await keyValueStore.read(_keyOf(endpoint));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final AuthSession session;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('会话记录不是 JSON 对象');
      }
      session = AuthSession.fromStorageJson(
        Map<String, Object?>.from(decoded),
      );
    } on FormatException catch (error, stackTrace) {
      // 损坏记录不能静默当成「未登录」：清除并如实上报。
      await clear(endpoint);
      throw AppFailure.storage(
        message: '本机保存的登录状态已损坏，已清除，请重新登录。',
        cause: error,
        stackTrace: stackTrace,
      );
    }
    if (session.endpoint != endpoint) {
      // 跨端串用属于异常数据：清除而不放行。
      await clear(endpoint);
      return null;
    }
    return session;
  }

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {
    if (session.endpoint != endpoint) {
      throw ArgumentError(
        '会话入口(${session.endpoint.name})与写入入口(${endpoint.name})不一致。',
      );
    }
    await keyValueStore.write(_keyOf(endpoint), jsonEncode(session.toStorageJson()));
  }

  @override
  Future<void> clear(ClientEndpoint endpoint) =>
      keyValueStore.delete(_keyOf(endpoint));
}
