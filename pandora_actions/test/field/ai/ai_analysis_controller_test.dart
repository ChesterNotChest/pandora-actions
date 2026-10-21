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

/// 八月已关闭一条、九月进行中一条：切月前后任务统计有明显差异。
AiAnalysisSnapshot _crossMonthSnapshot() => snapshotWith(
  tasks: <AiTaskRecord>[
    taskRecord(
      id: 'august',
      status: TaskStatus.closed,
      dueAt: instantOn(const AiDay(2026, 8, 5)),
    ),
    taskRecord(
      id: 'september',
      status: TaskStatus.ongoing,
      dueAt: instantOn(const AiDay(2026, 9, 20)),
    ),
  ],
  journals: <AiJournalRecord>[journalRecord('j1', const AiDay(2026, 9, 9))],
  report: reportWith(),
);

/// 本人当日最近一次生成失败、服务端允许重试的读取结果。
AiAnalysisSnapshot _retryableSnapshot({bool canRetry = true}) => snapshotWith(
  tasks: <AiTaskRecord>[
    taskRecord(
      id: '1',
      status: TaskStatus.closed,
      dueAt: instantOn(const AiDay(2026, 9, 3)),
    ),
  ],
  journals: <AiJournalRecord>[journalRecord('j1', const AiDay(2026, 9, 9))],
  report: reportWith(reportDate: kPreviousReportDay),
  generationFailure: const AiGenerationFailure(
    message: '服务暂时不可用，本次报告未能生成。',
    code: 'AI_UPSTREAM_FAILED',
  ),
  canRetry: canRetry,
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

  group('任务统计月份', () {
    test('默认当前月；切到历史月只重算任务统计，日志与报告保持原日期', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_crossMonthSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      expect(controller.selectedMonth, const AiMonth(2026, 9));
      expect(controller.objective!.task.month, const AiMonth(2026, 9));
      expect(controller.objective!.task.completionPercent, 0);
      expect(controller.objective!.journal.month, const AiMonth(2026, 9));

      controller.selectTaskMonth(const AiMonth(2026, 8));

      expect(controller.selectedMonth, const AiMonth(2026, 8));
      expect(controller.objective!.task.month, const AiMonth(2026, 8));
      expect(controller.objective!.task.closed, 1);
      expect(controller.objective!.task.denominator, 1);
      expect(controller.objective!.task.completionPercent, 100);
      // 日志仍按当前月与真实今天，报告日期仍是报告自身日期。
      expect(controller.objective!.journal.month, const AiMonth(2026, 9));
      expect(controller.objective!.journal.today, kToday);
      expect(controller.objective!.journal.recordedDaysInMonth, 1);
      expect(controller.report!.reportDate, kReportDay);
      // 切月只在本地重算，不重新读取报告/日志。
      expect(repository.loadCount, 1);
    });

    test('切月不改写日志当前月与今天，也不改写报告日期', () async {
      DateTime now = kNow;
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(_crossMonthSnapshot()),
        clock: () => now,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      expect(controller.objective!.journal.today, kToday);

      // 即使运行时钟已跨日/跨月，切月仍只重算任务统计；日志与报告以下一次
      // 读取为准，不由切月动作顺带改写。
      now = DateTime.utc(2026, 10, 1, 2);
      controller.selectTaskMonth(const AiMonth(2026, 8));

      expect(controller.objective!.task.month, const AiMonth(2026, 8));
      expect(controller.objective!.journal.month, const AiMonth(2026, 9));
      expect(controller.objective!.journal.today, kToday);
      expect(controller.objective!.journal.recordedDaysInMonth, 1);
      expect(controller.report!.reportDate, kReportDay);
    });

    test('读取回包前切月：迟到结果不把统计月份改回当前月', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> pending = controller.loadIfNeeded();
      controller.selectTaskMonth(const AiMonth(2026, 8));
      repository.complete(0, _crossMonthSnapshot());
      await pending;

      expect(controller.selectedMonth, const AiMonth(2026, 8));
      expect(controller.objective!.task.month, const AiMonth(2026, 8));
      expect(controller.objective!.task.completionPercent, 100);
      expect(controller.objective!.journal.month, const AiMonth(2026, 9));
      expect(controller.report!.reportDate, kReportDay);
    });

    test('跨月刷新：停留在当前月时跟随新月份，选择历史月后保持选择', () async {
      DateTime now = kNow;
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(_crossMonthSnapshot());
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => now,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      expect(controller.selectedMonth, const AiMonth(2026, 9));

      now = DateTime.utc(2026, 10, 1, 2); // 东八区 2026-10-01 10:00
      await controller.refresh();
      expect(controller.selectedMonth, const AiMonth(2026, 10));
      expect(controller.objective!.task.month, const AiMonth(2026, 10));
      expect(controller.objective!.journal.month, const AiMonth(2026, 10));

      controller.selectTaskMonth(const AiMonth(2026, 8));
      now = DateTime.utc(2026, 11, 1, 2);
      await controller.refresh();
      expect(controller.selectedMonth, const AiMonth(2026, 8));
      expect(controller.objective!.task.month, const AiMonth(2026, 8));
      expect(controller.objective!.journal.month, const AiMonth(2026, 11));

      // 再选回当前月后恢复跟随。
      controller.selectTaskMonth(const AiMonth(2026, 11));
      now = DateTime.utc(2026, 12, 1, 2);
      await controller.refresh();
      expect(controller.selectedMonth, const AiMonth(2026, 12));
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

  group('异步生成状态', () {
    test('读取 IN_PROGRESS：只标记生成中，不出现失败或重试资格', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(generationState: AiGenerationState.inProgress),
        ),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.generationInProgress, isTrue);
      expect(controller.generationFailure, isNull);
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.report, isNull);
    });

    test('读取 NO_CONTENT：如实标记无内容，不出现重试资格', () async {
      final AiAnalysisController controller = AiAnalysisController(
        repository: StubAiAnalysisRepository.returning(
          snapshotWith(generationState: AiGenerationState.noContent),
        ),
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();

      expect(controller.generationNoContent, isTrue);
      expect(controller.generationFailure, isNull);
      expect(controller.canRetryGeneration, isFalse);
    });

    test('重试受理 IN_PROGRESS：不把 accepted 当已生成，旧报告保留', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(),
            retryResult: retryResultWith(
              report: reportWith(reportDate: kPreviousReportDay),
              generationState: AiGenerationState.inProgress,
              canRetry: false,
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();

      expect(repository.retryCount, 1);
      expect(repository.loadCount, 1, reason: '受理后不轮询');
      expect(controller.generationInProgress, isTrue);
      expect(controller.generationFailure, isNull);
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.retryFailure, isNull);
    });

    test('受理后不轮询；之后刷新真实读取成功报告', () async {
      int loads = 0;
      final StubAiAnalysisRepository repository = StubAiAnalysisRepository(
        (DateTime now) async {
          loads++;
          if (loads == 1) return _retryableSnapshot();
          return snapshotWith(report: reportWith(reportDate: kReportDay));
        },
        onRetry: (DateTime now) async => retryResultWith(
          generationState: AiGenerationState.inProgress,
          canRetry: false,
        ),
      );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();
      expect(repository.loadCount, 1);

      await controller.refresh();

      expect(repository.loadCount, 2);
      expect(controller.generationInProgress, isFalse);
      expect(controller.generationFailure, isNull);
      expect(controller.report!.reportDate, kReportDay);
      expect(controller.canRetryGeneration, isFalse);
    });
  });

  group('生成重试', () {
    test('canRetry 为 false 时不发起重试，也不出现资格', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(canRetry: false),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.canStartRetryGeneration, isFalse);

      await controller.retryGeneration();

      expect(repository.retryCount, 0);
      expect(controller.isRetrying, isFalse);
      expect(controller.retryFailure, isNull);
      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.generationFailure, isNotNull);
    });

    test('重试若直接返回成功快照：按真实报告更新、保留任务日志、资格关闭', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(),
            retryResult: retryResultWith(
              report: reportWith(reportDate: kReportDay),
              canRetry: false,
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      expect(controller.canRetryGeneration, isTrue);

      await controller.retryGeneration();

      expect(repository.retryCalls.single, kNow);
      expect(repository.loadCount, 1, reason: '重试不重新读取任务/日志');
      expect(controller.report!.reportDate, kReportDay);
      expect(controller.generationFailure, isNull);
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.isRetrying, isFalse);
      expect(controller.objective!.task.completionPercent, 100);
      expect(controller.objective!.journal.recordedDaysInMonth, 1);
    });

    test('重试进行中禁用并防连点', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> loading = controller.loadIfNeeded();
      repository.complete(0, _retryableSnapshot());
      await loading;
      expect(controller.canStartRetryGeneration, isTrue);

      final Future<void> pending = controller.retryGeneration();
      expect(controller.isRetrying, isTrue);
      expect(controller.canStartRetryGeneration, isFalse);

      await controller.retryGeneration();
      expect(repository.retryCount, 1);

      repository.completeRetry(
        0,
        retryResultWith(report: reportWith(reportDate: kReportDay)),
      );
      await pending;

      expect(controller.isRetrying, isFalse);
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.report!.reportDate, kReportDay);
    });

    test('重试返回失败结果时保留旧报告与原失败提示', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(),
            retryResult: retryResultWith(
              report: reportWith(reportDate: kPreviousReportDay),
              generationFailure: const AiGenerationFailure(
                message: '本次重试仍未生成成功。',
                code: 'AI_UPSTREAM_FAILED',
              ),
              canRetry: false,
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();

      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.generationFailure!.message, '本次重试仍未生成成功。');
      expect(controller.retryFailure, isNull, reason: '生成失败不等于重试动作失败');
      expect(controller.canRetryGeneration, isFalse);
    });

    test('失败结果未带回旧报告时仍保留既有报告', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(),
            retryResult: retryResultWith(
              generationFailure: const AiGenerationFailure(
                message: '本次重试仍未生成成功。',
              ),
              canRetry: true,
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();

      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.generationFailure, isNotNull);
      expect(controller.canRetryGeneration, isTrue);
    });

    test('重试动作失败保留旧快照、可再次重试', () async {
      final StubAiAnalysisRepository repository =
          StubAiAnalysisRepository.returning(
            _retryableSnapshot(),
            retryError: const AppFailure(
              FailureKind.server,
              code: 'INTERNAL_ERROR',
              message: '服务暂时不可用，请稍后再试。',
            ),
          );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();

      expect(controller.retryFailure!.kind, FailureKind.server);
      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.generationFailure, isNotNull);
      expect(controller.canRetryGeneration, isTrue);
      expect(controller.isRetrying, isFalse);
      expect(repository.loadCount, 1);
    });

    test('服务端拒绝后重新读取资格，入口按最新 canRetry 关闭', () async {
      int loads = 0;
      final StubAiAnalysisRepository repository = StubAiAnalysisRepository(
        (DateTime now) async {
          loads++;
          if (loads == 1) return _retryableSnapshot();
          return _retryableSnapshot(canRetry: false);
        },
        onRetry: (DateTime now) async => throw const AppFailure(
          FailureKind.conflict,
          code: 'STATE_CONFLICT',
          message: '本次生成已不可重试，请刷新后查看。',
        ),
      );
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      await controller.loadIfNeeded();
      await controller.retryGeneration();

      expect(repository.loadCount, 2);
      expect(controller.retryFailure!.kind, FailureKind.conflict);
      expect(controller.canRetryGeneration, isFalse);
      expect(controller.report!.reportDate, kPreviousReportDay);
    });

    test('重试超时按失败处理，旧报告仍在且可再次重试', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
        timeout: const Duration(milliseconds: 20),
      );
      addTearDown(controller.dispose);

      final Future<void> loading = controller.loadIfNeeded();
      repository.complete(0, _retryableSnapshot());
      await loading;

      final Future<void> pending = controller.retryGeneration();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await pending;

      expect(controller.retryFailure!.kind, FailureKind.timeout);
      expect(controller.report!.reportDate, kPreviousReportDay);
      expect(controller.generationFailure, isNotNull);
      expect(controller.canRetryGeneration, isTrue);
      expect(controller.isRetrying, isFalse);
    });

    test('重试进行中普通刷新不叠加读取', () async {
      final ScriptedAiAnalysisRepository repository =
          ScriptedAiAnalysisRepository();
      final AiAnalysisController controller = AiAnalysisController(
        repository: repository,
        clock: () => kNow,
      );
      addTearDown(controller.dispose);

      final Future<void> loading = controller.loadIfNeeded();
      repository.complete(0, _retryableSnapshot());
      await loading;

      final Future<void> pending = controller.retryGeneration();
      await controller.refresh();
      expect(repository.loadCount, 1);

      repository.completeRetry(
        0,
        retryResultWith(report: reportWith(reportDate: kReportDay)),
      );
      await pending;
      expect(controller.report!.reportDate, kReportDay);
    });
  });
}
