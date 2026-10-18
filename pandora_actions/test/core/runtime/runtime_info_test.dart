import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/adapters/auth_repository_adapter.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';

void main() {
  group('运行时信息解析', () {
    test('管理端 Web 默认基础路径为 /admins/，员工端为 /', () {
      final admin = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.admin,
        defines: const <String, String>{},
        isWeb: true,
        isRelease: true,
        isProfile: false,
        startedAt: DateTime(2026, 11, 1),
      );
      final field = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{},
        isWeb: true,
        isRelease: false,
        isProfile: false,
        startedAt: DateTime(2026, 11, 1),
      );

      expect(admin.baseHref, '/admins/');
      expect(admin.buildMode, 'release');
      expect(admin.isReleaseBuild, isTrue);
      expect(admin.rendererLabel, 'canvaskit');
      expect(field.baseHref, '/');
      expect(field.buildMode, 'debug');
    });

    test('原生端没有 Web 基础路径，渲染器标为原生', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{},
        isWeb: false,
        isRelease: true,
        isProfile: false,
      );

      expect(info.baseHref, isNull);
      expect(info.rendererLabel, '原生');
      expect(info.platformLabel, isNotEmpty);
    });

    test('注入项覆盖版本、构建标识与后端地址', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.admin,
        defines: const <String, String>{
          'PANDORA_APP_VERSION': '2.3.4+5',
          'PANDORA_BUILD_LABEL': 'ci-1024',
          'PANDORA_API_BASE_URL': 'https://pandora.example.com',
          'PANDORA_BASE_HREF': '/admins/',
          'PANDORA_RENDERER': 'canvaskit',
        },
        isWeb: true,
        isRelease: true,
        isProfile: false,
      );

      expect(info.appVersion, '2.3.4+5');
      expect(info.buildLabel, 'ci-1024');
      expect(info.apiBaseUrl.toString(), 'https://pandora.example.com');
      expect(info.hasApiBaseUrl, isTrue);
    });

    test('未配置后端地址时不伪造地址', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{'PANDORA_API_BASE_URL': ''},
        isWeb: false,
        isRelease: true,
        isProfile: false,
      );

      expect(info.apiBaseUrl, isNull);
      expect(info.hasApiBaseUrl, isFalse);
    });

    test('疑似凭据的注入项不出现在可见信息里', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{
          'PANDORA_APP_VERSION': '1.0.0',
          'PANDORA_SESSION_TOKEN': 'should-not-appear',
          'PANDORA_AI_API_KEY': 'should-not-appear-either',
          'PANDORA_BUILD_LABEL': '',
        },
        isWeb: false,
        isRelease: true,
        isProfile: false,
      );

      expect(info.safeDefines.keys, contains('PANDORA_APP_VERSION'));
      expect(info.safeDefines.keys, isNot(contains('PANDORA_SESSION_TOKEN')));
      expect(info.safeDefines.keys, isNot(contains('PANDORA_AI_API_KEY')));
      expect(info.safeDefines.values, isNot(contains('should-not-appear')));
      expect(
        info.safeDefines.values,
        isNot(contains('should-not-appear-either')),
      );
      expect(info.safeDefines.keys, isNot(contains('PANDORA_BUILD_LABEL')));
    });

    test('展示行覆盖入口、平台、构建模式与渲染器', () {
      final info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.admin,
        defines: const <String, String>{},
        isWeb: true,
        isRelease: true,
        isProfile: false,
      );

      final labels = info.displayRows.map((row) => row.label).toList();
      expect(labels, containsAll(<String>['入口', '运行平台', '构建模式', '渲染器', '版本']));
      expect(labels, contains('基础路径'));
      final apiRow = info.displayRows.firstWhere((row) => row.label == '后端地址');
      expect(apiRow.value, contains('未配置'));
    });
  });

  group('接口适配隔离层（未配置后端地址时）', () {
    test('无后端地址时明确报告不可用，不伪登录', () {
      expect(AuthRepositoryAdapter.isContractConnected, isFalse);
      expect(
        AuthRepositoryAdapter.pendingReason,
        contains('PANDORA_API_BASE_URL'),
      );
    });

    test('两个入口都返回明确失败的鉴权端口，且端绑定正确', () async {
      for (final endpoint in ClientEndpoint.values) {
        final info = RuntimeInfo.resolve(
          endpoint: endpoint,
          defines: const <String, String>{},
          isWeb: endpoint.isAdmin,
          isRelease: true,
          isProfile: false,
        );
        final repository = AuthRepositoryAdapter.create(info);

        expect(repository.endpoint, endpoint);
        await expectLater(
          repository.login(username: 'u', password: 'p'),
          throwsA(
            isA<AppFailure>().having(
              (failure) => failure.kind,
              'kind',
              FailureKind.backendUnavailable,
            ),
          ),
        );
      }
    });
  });
}
