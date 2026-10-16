import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import 'fakes.dart';

void main() {
  group('统一失败类型', () {
    test('未连接后端时是明确失败且可重试，绝不表达成功', () {
      final failure = AppFailure.backendUnavailable();

      expect(failure.kind, FailureKind.backendUnavailable);
      expect(failure.userMessage, '服务暂时不可用，请稍后重试。');
      expect(failure.isRetryable, isTrue);
      expect(failure.requiresReauthentication, isFalse);
      expect(failure.blocksAdminWorkspace, isFalse);
      // 用户可见文案不得暴露契约/适配器等实现细节。
      expect(failure.userMessage, isNot(contains('契约')));
      expect(failure.userMessage, isNot(contains('适配器')));
      expect(failure.userMessage, isNot(contains('RuntimeScope')));
    });

    test('401 归类为凭据失效并要求重新登录，且保留原始状态码', () {
      final failure = AppFailure.fromHttpStatus(401);

      expect(failure.kind, FailureKind.unauthorized);
      expect(failure.requiresReauthentication, isTrue);
      expect(failure.statusCode, 401);
      expect(failure.diagnostic, contains('status: 401'));
    });

    test('403 不会被自动当成管理端准入拒绝（避免猜后端契约）', () {
      final failure = AppFailure.fromHttpStatus(403);

      expect(failure.kind, FailureKind.forbidden);
      expect(failure.statusCode, 403);
      expect(failure.blocksAdminWorkspace, isFalse);
      expect(failure.userMessage, '当前账号没有执行该操作的权限。');
    });

    test('准入拒绝与准入结论缺失都阻断管理端工作区', () {
      final denied = AppFailure.admissionDenied();
      final missing = AppFailure.adminAdmissionUnavailable();

      expect(denied.kind, FailureKind.admissionDenied);
      expect(denied.userMessage, '没有管理端登录资格。');
      expect(denied.blocksAdminWorkspace, isTrue);

      expect(missing.kind, FailureKind.admissionUnavailable);
      expect(missing.blocksAdminWorkspace, isTrue);
      expect(missing.userMessage, '暂时无法确认管理端登录资格，请稍后重试。');
      expect(missing.userMessage, isNot(contains('契约')));
    });

    test('状态码映射覆盖校验、冲突、限流与服务端失败，并保留状态码', () {
      expect(AppFailure.fromHttpStatus(400).kind, FailureKind.validation);
      expect(AppFailure.fromHttpStatus(400).statusCode, 400);
      expect(AppFailure.fromHttpStatus(422).kind, FailureKind.validation);
      expect(AppFailure.fromHttpStatus(422).statusCode, 422);
      expect(AppFailure.fromHttpStatus(404).kind, FailureKind.notFound);
      expect(AppFailure.fromHttpStatus(404).statusCode, 404);
      expect(AppFailure.fromHttpStatus(409).kind, FailureKind.conflict);
      expect(AppFailure.fromHttpStatus(409).statusCode, 409);
      expect(AppFailure.fromHttpStatus(429).kind, FailureKind.rateLimited);
      expect(AppFailure.fromHttpStatus(429).statusCode, 429);
      expect(AppFailure.fromHttpStatus(500).kind, FailureKind.server);
      expect(AppFailure.fromHttpStatus(500).statusCode, 500);
      expect(AppFailure.fromHttpStatus(503).isRetryable, isTrue);
    });

    test('校验失败的字段名可定位到具体输入', () {
      final failure = AppFailure.fromHttpStatus(
        400,
        fieldName: 'password',
        message: '口令过短',
      );

      expect(failure.kind, FailureKind.validation);
      expect(failure.fieldName, 'password');
      expect(failure.userMessage, '口令过短');
      expect(failure.statusCode, 400);
    });

    test('任意异常归一化为失败类型，已有 AppFailure 原样返回', () {
      final original = AppFailure.network();
      expect(identical(AppFailure.from(original), original), isTrue);

      expect(
        AppFailure.from(TimeoutException('slow')).kind,
        FailureKind.timeout,
      );
      expect(
        AppFailure.from(const FormatException('bad json')).kind,
        FailureKind.malformedResponse,
      );
      expect(AppFailure.from(StateError('boom')).kind, FailureKind.unknown);
      expect(
        AppFailure.from(Exception('x')).isRetryable,
        isFalse,
        reason: '未归类失败不应鼓励盲目重试',
      );
    });

    test('诊断字符串不含凭据也不含堆栈', () {
      final failure = AppFailure(
        FailureKind.unauthorized,
        code: 'UNAUTHENTICATED',
        statusCode: 401,
      );

      expect(failure.diagnostic, contains('unauthorized'));
      expect(failure.diagnostic, contains('UNAUTHENTICATED'));
      expect(failure.diagnostic, isNot(contains('password')));
      expect(failure.toString(), failure.diagnostic);
    });
  });

  group('未连接的鉴权端口', () {
    test('每个动作都明确失败，不返回伪会话；细节只进开发记录', () async {
      const repository = UnavailableAuthRepository(
        endpoint: ClientEndpoint.admin,
        reason: '测试替身未接入真实适配器',
      );
      final session = fakeSession(endpoint: ClientEndpoint.admin);

      expect(repository.endpoint, ClientEndpoint.admin);

      await expectLater(
        repository.login(username: 'u', password: 'p'),
        throwsA(
          isA<AppFailure>()
              .having((f) => f.kind, 'kind', FailureKind.backendUnavailable)
              .having((f) => f.code, 'code', 'AUTH_UNAVAILABLE')
              .having((f) => f.userMessage, 'message', '登录暂时不可用，请稍后重试。')
              .having(
                (f) => f.developerDetail,
                'developerDetail',
                contains('测试替身未接入真实适配器'),
              ),
        ),
      );
      await expectLater(
        repository.logout(session),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.userMessage,
            'message',
            '退出暂时无法完成，请稍后重试。',
          ),
        ),
      );
      await expectLater(
        repository.refreshSession(session),
        throwsA(
          isA<AppFailure>().having(
            (f) => f.userMessage,
            'message',
            '暂时无法校验登录状态，请稍后重试。',
          ),
        ),
      );
    });
  });
}
