import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_repository.dart';
import 'package:pandora_actions/field/features/ai/ai_copy.dart';

import 'ai_test_support.dart';

/// 产品可见文案里**不得**出现的实现状态词（接口 / 适配器 / 契约 / Mock / 字段名）。
///
/// 这些词只允许出现在代码注释、`AppFailure.developerDetail` 与 coverage 里。
const List<String> _implementationWords = <String>[
  '接口',
  '适配器',
  '契约',
  'OpenAPI',
  'openapi',
  'Mock',
  'mock',
  'DTO',
  '派生',
  '尚未接入',
];

void _expectPlainUserCopy(String text, {required String reason}) {
  expect(text, isNotEmpty, reason: reason);
  for (final String word in _implementationWords) {
    expect(text, isNot(contains(word)), reason: '$reason：不应出现「$word」');
  }
}

/// 未连接真实后端时的默认实现必须**如实失败**：
/// 不返回空结果、不返回演示数据、不把缺席当成成功；
/// 且失败说明是普通用户能看懂的话，不含实现状态。
void main() {
  group('默认未连接实现', () {
    test('load 抛出 backendUnavailable，而不是返回空快照', () async {
      const UnavailableAiAnalysisRepository repository =
          UnavailableAiAnalysisRepository();

      await expectLater(
        repository.load(now: kNow),
        throwsA(isFailureOfKind(FailureKind.backendUnavailable)),
      );
    });

    test('retry 同样如实失败，不返回伪造成功', () async {
      const UnavailableAiAnalysisRepository repository =
          UnavailableAiAnalysisRepository();

      await expectLater(
        repository.retry(now: kNow),
        throwsA(isFailureOfKind(FailureKind.backendUnavailable)),
      );
    });

    test('失败说明是普通可理解的服务不可用文案，不是空串也不是实现状态', () async {
      const UnavailableAiAnalysisRepository repository =
          UnavailableAiAnalysisRepository();
      AppFailure? captured;
      try {
        await repository.load(now: kNow);
      } on AppFailure catch (failure) {
        captured = failure;
      }

      expect(captured, isNotNull);
      expect(captured!.userMessage, AiCopy.serviceUnavailableMessage);
      _expectPlainUserCopy(captured.userMessage, reason: '默认未连接实现的失败说明');
      expect(captured.kind, isNot(FailureKind.forbidden));
      expect(captured.isRetryable, isTrue);
    });

    test('诊断补充说明只进 developerDetail，不展示给用户', () async {
      const UnavailableAiAnalysisRepository repository =
          UnavailableAiAnalysisRepository(
            detail: '缺少 backend--ai-report 派生契约。',
          );

      AppFailure? captured;
      try {
        await repository.load(now: kNow);
      } on AppFailure catch (failure) {
        captured = failure;
      }

      expect(captured, isNotNull);
      expect(captured!.kind, FailureKind.backendUnavailable);
      // 用户可见文案仍是普通说明……
      expect(captured.userMessage, AiCopy.serviceUnavailableMessage);
      _expectPlainUserCopy(captured.userMessage, reason: '带 detail 时的失败说明');
      // ……技术细节只在诊断字段里。
      expect(captured.developerDetail, '缺少 backend--ai-report 派生契约。');
      expect(captured.diagnostic, contains('backend--ai-report'));
    });
  });

  group('失败归一化', () {
    test('共用加载协调的超时与取消分别映射为 timeout / cancelled，文案为普通说明', () {
      final AppFailure timeout = mapAiReadFailure(
        const LoadTimeout(Duration(seconds: 10)),
      );
      final AppFailure cancelled = mapAiReadFailure(
        const LoadCancelled('本轮读取已作废'),
      );

      expect(timeout.kind, FailureKind.timeout);
      expect(timeout.userMessage, AiCopy.readTimeoutMessage);
      _expectPlainUserCopy(timeout.userMessage, reason: '超时文案');
      expect(timeout.isRetryable, isTrue);

      expect(cancelled.kind, FailureKind.cancelled);
      expect(cancelled.userMessage, AiCopy.readCancelledMessage);
      _expectPlainUserCopy(cancelled.userMessage, reason: '取消文案');
      // 协调器的技术性 reason 只作诊断用。
      expect(cancelled.developerDetail, '本轮读取已作废');
    });

    test('已是 AppFailure 的原样透传，权限与上游失败仍可区分', () {
      const AppFailure denied = AppFailure(
        FailureKind.forbidden,
        code: 'FORBIDDEN',
        message: '无权读取。',
      );
      const AppFailure upstream = AppFailure(
        FailureKind.server,
        code: 'AI_UPSTREAM_FAILED',
        message: '上游失败。',
      );

      expect(mapAiReadFailure(denied).kind, FailureKind.forbidden);
      expect(mapAiReadFailure(upstream).code, 'AI_UPSTREAM_FAILED');
      expect(upstream.userMessage, '上游失败。');
      expect(denied.userMessage, '无权读取。');
    });

    test('未预期异常归一化为 unknown，文案仍是普通说明且不含异常细节', () {
      final AppFailure failure = mapAiReadFailure(StateError('boom'));

      expect(failure.kind, FailureKind.unknown);
      expect(failure.userMessage, AiCopy.loadFailedFallbackMessage);
      expect(failure.userMessage, isNot(contains('boom')));
      expect(failure.userMessage, isNot(contains('StateError')));
      _expectPlainUserCopy(failure.userMessage, reason: '未预期异常文案');
    });
  });

  group('重试失败归一化', () {
    test('超时映射为 timeout，文案是重试自己的普通说明', () {
      final AppFailure failure = mapAiRetryFailure(
        TimeoutException('retry timeout', const Duration(seconds: 10)),
      );

      expect(failure.kind, FailureKind.timeout);
      expect(failure.userMessage, AiCopy.retryTimeoutMessage);
      _expectPlainUserCopy(failure.userMessage, reason: '重试超时文案');
    });

    test('未归类失败使用重试兜底文案，不暴露异常细节', () {
      final AppFailure failure = mapAiRetryFailure(StateError('boom'));

      expect(failure.kind, FailureKind.unknown);
      expect(failure.userMessage, AiCopy.retryFailedFallbackMessage);
      expect(failure.userMessage, isNot(contains('boom')));
      _expectPlainUserCopy(failure.userMessage, reason: '重试未归类文案');
    });

    test('服务端拒绝保留既有失败类别，供控制器判断是否刷新资格', () {
      const AppFailure rejected = AppFailure(
        FailureKind.conflict,
        code: 'STATE_CONFLICT',
        message: '本次生成已不可重试，请刷新后查看。',
      );

      final AppFailure failure = mapAiRetryFailure(rejected);
      expect(failure.kind, FailureKind.conflict);
      expect(failure.code, 'STATE_CONFLICT');
    });
  });
}
