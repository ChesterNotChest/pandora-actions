import 'in_memory_session_store.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import 'fakes.dart';

void main() {
  group('会话存储（SecureSessionStore）', () {
    test('两端使用彼此隔离的存储键', () {
      final fieldKey =
          SecureSessionStore.storageKeyFor(ClientEndpoint.field);
      final adminKey =
          SecureSessionStore.storageKeyFor(ClientEndpoint.admin);

      expect(fieldKey, 'pandora.auth.session.field');
      expect(adminKey, 'pandora.auth.session.admin');
      expect(fieldKey, isNot(adminKey));
    });

    test('写入后可以原样读回（含准入结论）', () async {
      final keyValue = MemoryKeyValueStore();
      final store = SecureSessionStore(keyValueStore: keyValue);
      final session = fakeAdminSession(admission: AdminAdmission.granted);

      await store.write(ClientEndpoint.admin, session);
      final restored = await store.read(ClientEndpoint.admin);

      expect(restored, isNotNull);
      expect(restored!.token, session.token);
      expect(restored.user, session.user);
      expect(restored.endpoint, ClientEndpoint.admin);
      expect(restored.adminAdmission, AdminAdmission.granted);
      expect(restored.expiresAt, session.expiresAt);
    });

    test('清除一端不影响另一端', () async {
      final keyValue = MemoryKeyValueStore();
      final store = SecureSessionStore(keyValueStore: keyValue);
      await store.write(ClientEndpoint.field, fakeSession());
      await store.write(ClientEndpoint.admin, fakeAdminSession());

      await store.clear(ClientEndpoint.admin);

      expect(await store.read(ClientEndpoint.admin), isNull);
      expect(await store.read(ClientEndpoint.field), isNotNull);
    });

    test('会话入口与写入入口不一致时抛参数错误', () async {
      final store = SecureSessionStore(keyValueStore: MemoryKeyValueStore());

      await expectLater(
        store.write(ClientEndpoint.field, fakeAdminSession()),
        throwsArgumentError,
      );
    });

    test('损坏记录按失败上报并清除，不静默当作未登录', () async {
      final keyValue = MemoryKeyValueStore(<String, String>{
        SecureSessionStore.storageKeyFor(ClientEndpoint.field):
            '{not-json',
      });
      final store = SecureSessionStore(keyValueStore: keyValue);

      await expectLater(
        store.read(ClientEndpoint.field),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.kind, 'kind', FailureKind.storage)
              .having((f) => f.userMessage, 'message', contains('已损坏')),
        ),
      );
      expect(
        keyValue.values.containsKey(
          SecureSessionStore.storageKeyFor(ClientEndpoint.field),
        ),
        isFalse,
        reason: '损坏记录必须被清除，否则每次启动都会失败',
      );
    });

    test('缺少字段的记录同样按损坏处理', () async {
      final keyValue = MemoryKeyValueStore(<String, String>{
        SecureSessionStore.storageKeyFor(ClientEndpoint.field):
            jsonEncode(<String, Object?>{'endpoint': 'field'}),
      });
      final store = SecureSessionStore(keyValueStore: keyValue);

      await expectLater(
        store.read(ClientEndpoint.field),
        throwsA(isA<AppFailure>()),
      );
    });

    test('记录属于另一端时清除并视为未登录（防止跨端串用）', () async {
      final keyValue = MemoryKeyValueStore();
      final store = SecureSessionStore(keyValueStore: keyValue);
      // 直接把管理端会话写进员工端键，模拟数据错乱。
      keyValue.values[SecureSessionStore.storageKeyFor(ClientEndpoint.field)] =
          jsonEncode(fakeAdminSession().toStorageJson());

      final restored = await store.read(ClientEndpoint.field);

      expect(restored, isNull);
      expect(
        keyValue.values.containsKey(
          SecureSessionStore.storageKeyFor(ClientEndpoint.field),
        ),
        isFalse,
      );
    });

    test('管理端记录缺少准入结论时按失败关闭解析', () {
      final json = fakeAdminSession().toStorageJson()..remove('adminAdmission');

      final session = AuthSession.fromStorageJson(
        Map<String, Object?>.from(json),
      );

      expect(session.adminAdmission, AdminAdmission.unavailable);
      expect(session.canEnterAdminWorkspace, isFalse);
    });

    test('员工端记录默认不适用管理端准入', () {
      final json = fakeSession().toStorageJson()..remove('adminAdmission');

      final session = AuthSession.fromStorageJson(
        Map<String, Object?>.from(json),
      );

      expect(session.adminAdmission, AdminAdmission.notApplicable);
    });

    test('会话输出不包含凭据', () {
      final session = fakeSession(token: 'super-secret-token');

      expect(session.toString(), isNot(contains('super-secret-token')));
      expect(session.toString(), contains('<redacted>'));
      expect(session.toString(), contains(session.user.id));
      // 存储格式含凭据是必要的，但它只交给 SessionStore。
      expect(session.toStorageJson()['token'], 'super-secret-token');
    });
  });

  group('内存存储替身（仅测试）', () {
    test('按端保存并统计调用次数', () async {
      final store = InMemorySessionStore();
      final session = fakeSession();

      await store.write(ClientEndpoint.field, session);
      expect(store.contains(ClientEndpoint.field), isTrue);
      expect(store.contains(ClientEndpoint.admin), isFalse);
      expect((await store.read(ClientEndpoint.field))?.token, session.token);

      await store.clear(ClientEndpoint.field);
      expect(store.contains(ClientEndpoint.field), isFalse);
      expect(store.writeCount, 1);
      expect(store.readCount, 1);
      expect(store.clearCount, 1);
    });
  });
}
