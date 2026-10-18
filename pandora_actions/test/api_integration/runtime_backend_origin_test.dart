import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/adapters/auth_repository_adapter.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';

void main() {
  test('默认 Web 构建使用页面源，深链路径不会进入 API 基地址', () {
    final info = RuntimeInfo.resolve(
      endpoint: ClientEndpoint.admin,
      defines: const {},
      isWeb: true,
      pageUri: Uri.parse('https://example.test:8080/admins/org?q=team'),
    );
    expect(info.apiBaseUrl, Uri.parse('https://example.test:8080'));
    expect(AuthRepositoryAdapter.create(info), isA<BackendAuthRepository>());
  });

  test('显式后端配置优先，原生端不会推断服务地址', () {
    final configured = RuntimeInfo.resolve(
      endpoint: ClientEndpoint.admin,
      defines: const {'PANDORA_API_BASE_URL': 'https://api.example.test'},
      isWeb: true,
      pageUri: Uri.parse('https://web.example.test/admins/login'),
    );
    expect(configured.apiBaseUrl, Uri.parse('https://api.example.test'));
    final native = RuntimeInfo.resolve(
      endpoint: ClientEndpoint.field,
      defines: const {},
      isWeb: false,
      pageUri: Uri.parse('https://web.example.test'),
    );
    expect(native.apiBaseUrl, isNull);
  });
}
