import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/load_coordinator.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_controller.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_repository.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';

import 'ai_test_support.dart';

AiAnalysisSnapshot _typicalSnapshot() => snapshotWith(
  tasks: <AiTaskRecord>[
    taskRecord(
      id: '1',
      status: TaskStatus.closed,
      dueAt: instantOn(const AiDay(2026, 9, 3)),
    ),
    taskRecord(
      id: '2',
      status: TaskStatus.ongoing,
      dueAt: instantOn(const AiDay(2026, 9, 20)),
    ),
  ],
  journals: <AiJournalRecord>[journalRecord('j1', const AiDay(2026, 9, 9))],
  report: reportWith(),
);

void main() {
  group('读取', () {
    test('首屏读取成功：客观数据由任务与日志算出，报告与报告日期可见', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_typicalSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.ready);
      expect(controller.failure, isNull);
      expect(controller.objective!.task.completionPercent, 50);
      expect(controller.objective!.journal.recordedDaysInMonth, 1);
      expect(controller.report!.reportDate, kReportDay);
      expect(controller.generationFailure, isNull);
      expect(repository.calls.single, kNow);
    });

    test('首屏仅一次：重复调用不重复请求', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_typicalSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.loadIfNeeded();
      await controller.loadIfNeeded();

      expect(repository.loadCount, 1);
    });

    test('默认未连接实现：如实失败且不产生任何客观数据或报告', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: const UnavailableAiAnalysisRepository(),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.failure!.kind, FailureKind.backendUnavailable);
      expect(controller.objective, isNull);
      expect(controller.report, isNull);
      expect(controller.hasData, isFalse);
    });

    test('在途读取不叠加并发：下拉刷新与重试合并到同一轮', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> first = controller.loadIfNeeded();
      final Future<void> second = controller.refresh();
      final Future<void> third = controller.retry();

      expect(repository.loadCount, 1);
      expect(controller.loadPhase, LoadPhase.loading);

      repository.complete(0, _typicalSnapshot());
      await Future.wait(<Future<void>>[first, second, third]);

      expect(controller.loadPhase, LoadPhase.ready);
      expect(repository.loadCount, 1);
    });

    test('刷新保留已展示内容：失败不清空旧数据，也不把它标为本次结果', () async {
      final AiAnalysisSnapshot snapshot = _typicalSnapshot();
      int call = 0;
      final StubAiAnalysisRepository repository = StubAiAnalysisRepository((
        DateTime now,
      ) async {
        call++;
        if (call == 1) return snapshot;
        throw const AppFailure(
          FailureKind.server,
          code: 'INTERNAL_ERROR',
          message: '服务端暂时不可用。',
        );
      });
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.refresh();

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.hasData, isTrue);
      expect(controller.objective!.task.completionPercent, 50);
      expect(controller.report!.reportDate, kReportDay);
      expect(controller.isRefreshing, isFalse);
      expect(controller.failure!.userMessage, '服务端暂时不可用。');
    });

    test('权限被拦截：denied 且不提供报告内容，不伪装成读取失败', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.failing(
            const AppFailure(
              FailureKind.forbidden,
              code: 'FORBIDDEN',
              message: '无权读取该用户的报告。',
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.isDenied, isTrue);
      expect(controller.report, isNull);
      expect(controller.objective, isNull);
    });

    test('未预期异常归一化为 AppFailure，仍有明确文字', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.failing(StateError('boom'));
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.failure!.kind, FailureKind.unknown);
      expect(controller.failure!.userMessage, isNotEmpty);
    });

    test('读取超时按失败处理，超时之后到达的响应不回写页面', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
        timeout: const Duration(milliseconds: 20),
      );
      addTearDown(controller.dispose);

      final Future<void> pending = controller.loadIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await pending;

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.failure!.kind, FailureKind.timeout);
      expect(controller.isLoading, isFalse);

      // 迟到响应：不得改写当前页面，也不得留下常驻加载态。
      repository.complete(0, _typicalSnapshot());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.loadPhase, LoadPhase.failed);
      expect(controller.objective, isNull);
      expect(controller.report, isNull);
    });

    test('超时后重新读取可成功，且不被上一轮迟到响应覆盖', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
        timeout: const Duration(milliseconds: 20),
      );
      addTearDown(controller.dispose);

      final Future<void> first = controller.loadIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await first;
      expect(controller.loadPhase, LoadPhase.failed);

      final Future<void> second = controller.retry();
      repository.complete(1, _typicalSnapshot());
      await second;
      expect(controller.loadPhase, LoadPhase.ready);
      expect(controller.objective!.task.completionPercent, 50);

      repository.complete(0, snapshotWith(report: reportWith(portrait: '- 旧')));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(controller.objective!.task.completionPercent, 50);
      expect(controller.report!.portrait, isNot('- 旧'));
    });
  });

  group('可见性', () {
    test('离开可见范围：作废在途读取、结束进行中、迟到响应不回写', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> pending = controller.loadIfNeeded();
      expect(controller.isLoading, isTrue);

      controller.invalidate();
      expect(controller.loadPhase, LoadPhase.idle);
      expect(controller.isLoading, isFalse);
      expect(controller.invalidationReason, 'hidden');

      repository.complete(0, _typicalSnapshot());
      await pending;
      await Future<void>.delayed(Duration.zero);

      expect(controller.loadPhase, LoadPhase.idle);
      expect(controller.objective, isNull);
      expect(controller.hasData, isFalse);
    });

    test('已有数据时离开可见范围：内容保留为可读，而非留在加载态', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_typicalSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      controller.invalidate();

      expect(controller.loadPhase, LoadPhase.ready);
      expect(controller.objective!.task.completionPercent, 50);
      expect(controller.isLoading, isFalse);
    });

    test('从未取到数据时重新可见会重新读取', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> pending = controller.loadIfNeeded();
      controller.invalidate();
      repository.complete(0, _typicalSnapshot());
      await pending;

      final Future<void> reload = controller.loadIfNeeded();
      expect(repository.loadCount, 2);

      repository.complete(1, _typicalSnapshot());
      await reload;
      expect(controller.loadPhase, LoadPhase.ready);
    });

    test('已取到数据时重新可见复用结果，不重复请求', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_typicalSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      controller.invalidate();
      await controller.loadIfNeeded();

      expect(repository.loadCount, 1);
    });
  });

  group('板块展开状态', () {
    test('初始全部为摘要（未展开）', () {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(_typicalSnapshot()),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      for (final AiSection section in AiSection.values) {
        expect(controller.isExpanded(section), isFalse, reason: section.label);
      }
    });

    test('展开个人画像后再展开近期建议：两个板块同时保持展开', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(_typicalSnapshot()),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);
      await controller.loadIfNeeded();

      controller.toggleSection(AiSection.portrait);
      controller.toggleSection(AiSection.recentAdvice);

      expect(controller.isExpanded(AiSection.portrait), isTrue);
      expect(controller.isExpanded(AiSection.recentAdvice), isTrue);
      expect(controller.isExpanded(AiSection.careerAdvice), isFalse);
    });

    test('收起其中一个：仅该板块回到摘要，其他板块状态不变', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(_typicalSnapshot()),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);
      await controller.loadIfNeeded();

      controller.toggleSection(AiSection.portrait);
      controller.toggleSection(AiSection.recentAdvice);
      controller.toggleSection(AiSection.portrait);

      expect(controller.isExpanded(AiSection.portrait), isFalse);
      expect(controller.isExpanded(AiSection.recentAdvice), isTrue);
    });

    test('刷新保留展开状态，且不触发任何生成动作', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_typicalSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);
      await controller.loadIfNeeded();

      controller.toggleSection(AiSection.careerAdvice);
      await controller.refresh();

      expect(controller.isExpanded(AiSection.careerAdvice), isTrue);
      expect(repository.loadCount, 2);
    });
  });

  group('生成失败', () {
    test('读取结果区分「有旧报告」与「本次生成失败」，并保留旧报告日期', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(
            report: reportWith(reportDate: kPreviousReportDay),
            generationFailure: const AiGenerationFailure(
              message: '服务暂时不可用，本次报告未能生成。',
              code: 'AI_UPSTREAM_FAILED',
              failedAt: null,
            ),
          ),
        ),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.ready);
      expect(controller.generationFailure!.code, 'AI_UPSTREAM_FAILED');
      expect(controller.report!.reportDate, kPreviousReportDay);
    });

    test('当天没有报告是成功的缺席状态，不是失败', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(snapshotWith()),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.loadPhase, LoadPhase.ready);
      expect(controller.failure, isNull);
      expect(controller.report, isNull);
      expect(controller.generationFailure, isNull);
      expect(controller.objective, isNotNull);
    });
  });
}
