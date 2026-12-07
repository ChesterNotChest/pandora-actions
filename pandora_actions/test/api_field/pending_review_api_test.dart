import 'package:chopper/chopper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/features/home/api/pending_review_api_probe.dart';

import 'support.dart';

/// 直接返回普通 JSON 的边界替身，用于覆盖生成客户端之外的防御性解析。
class _RawFieldApi implements FieldApi {
  const _RawFieldApi(this.raw);

  final Object? raw;

  @override
  String? get authorization => 'Bearer test-token';

  @override
  String? get currentUserId => '42';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) async => raw;

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?) request,
  }) => throw StateError('pending review probe does not read conditionally');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?, String?)
    request,
  }) => throw StateError('pending review probe does not read conditionally');
}

void main() {
  test('探针固定 status=PENDING_REVIEW&page=0&size=1，只取 total', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/tasks');
      expect(request.url.queryParametersAll['status'], <String>[
        'PENDING_REVIEW',
        'TO_BE_CLOSED',
      ]);
      expect(request.url.queryParameters['page'], '0');
      expect(request.url.queryParameters['size'], '1');
      expect(request.url.queryParameters.keys.toSet(), <String>{
        'status',
        'page',
        'size',
      }, reason: '不得增加本人、下属、日期、关键词或 associatedOnly 限制');
      return jsonResponse(<String, Object?>{
        // 探针不解析 items；即使列表项形状不适合卡片，也只读取 total。
        'items': <Object?>[
          <String, Object?>{'unexpected': 'shape'},
        ],
        'total': 3,
        'last': false,
      });
    });
    final api = await harness.build();
    addTearDown(harness.dispose);

    expect(await PendingReviewApiProbe(api).pendingReviewTotal(), 3);
    expect(harness.requests, hasLength(1));
    expect(harness.requests.single.url.path, '/api/tasks', reason: '不逐条读取任务详情');
  });

  test('401/403 以失败结束，不返回 0', () async {
    for (final int statusCode in <int>[401, 403]) {
      final FieldApiTestHarness harness = FieldApiTestHarness(
        (request) async => errorResponse(
          statusCode,
          code: statusCode == 401 ? 'UNAUTHORIZED' : 'FORBIDDEN',
          message: '无权读取待审核任务',
        ),
      );
      final api = await harness.build();
      addTearDown(harness.dispose);

      await expectLater(
        PendingReviewApiProbe(api).pendingReviewTotal(),
        throwsA(isA<AppFailure>()),
        reason: 'HTTP $statusCode 不得伪装成 0 条待审核',
      );
    }
  });

  test('缺失或非法 total 如实失败', () async {
    for (final Object? total in <Object?>[null, -1, '3']) {
      final Map<String, Object?> data = <String, Object?>{
        'items': <Object?>[],
        'last': true,
      };
      if (total != null) data['total'] = total;

      await expectLater(
        PendingReviewApiProbe(_RawFieldApi(data)).pendingReviewTotal(),
        throwsA(
          isA<AppFailure>().having(
            (AppFailure failure) => failure.kind,
            'kind',
            FailureKind.malformedResponse,
          ),
        ),
      );
    }
  });
}
