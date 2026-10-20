import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_repository.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';

/// 固定的「现在」：东八区 2026-09-10 10:00（= UTC 2026-09-10 02:00）。
final DateTime kNow = DateTime.utc(2026, 9, 10, 2);

final AiDay kToday = AiDay.of(kNow);

/// 东八区 2026-09-01 —— 已验证为周二。
const AiDay kReportDay = AiDay(2026, 9, 1);

/// 东八区 2026-08-31 —— 已验证为周一。
const AiDay kPreviousReportDay = AiDay(2026, 8, 31);

/// 立即返回固定结果（或固定失败）的替身。
///
/// 只用于测试：生产默认实现是 [UnavailableAiAnalysisRepository]，它如实失败，
/// 不会退回到这里的任何行为。
class StubAiAnalysisRepository implements AiAnalysisRepository {
  StubAiAnalysisRepository(this._onLoad, {this.onRetry});

  StubAiAnalysisRepository.returning(
    AiAnalysisSnapshot snapshot, {
    AiRetryResult? retryResult,
    Object? retryError,
  }) : _onLoad = ((DateTime now) async => snapshot),
       onRetry = retryError != null
           ? ((DateTime now) async => throw retryError)
           : retryResult == null
           ? null
           : ((DateTime now) async => retryResult);

  StubAiAnalysisRepository.failing(Object error, {Object? retryError})
    : _onLoad = ((DateTime now) async => throw error),
      onRetry = retryError == null
          ? null
          : ((DateTime now) async => throw retryError);

  final Future<AiAnalysisSnapshot> Function(DateTime now) _onLoad;
  final Future<AiRetryResult> Function(DateTime now)? onRetry;

  final List<DateTime> calls = <DateTime>[];
  final List<DateTime> retryCalls = <DateTime>[];

  int get loadCount => calls.length;

  int get retryCount => retryCalls.length;

  @override
  Future<AiAnalysisSnapshot> load({required DateTime now}) {
    calls.add(now);
    return _onLoad(now);
  }

  @override
  Future<AiRetryResult> retry({required DateTime now}) {
    retryCalls.add(now);
    final Future<AiRetryResult> Function(DateTime)? handler = onRetry;
    if (handler == null) {
      throw StateError('测试未配置重试返回值');
    }
    return handler(now);
  }
}

/// 由测试手动决定何时回包的替身（在途、超时、迟到响应用）。
class ScriptedAiAnalysisRepository implements AiAnalysisRepository {
  final List<Completer<AiAnalysisSnapshot>> pending =
      <Completer<AiAnalysisSnapshot>>[];

  final List<Completer<AiRetryResult>> pendingRetries =
      <Completer<AiRetryResult>>[];

  final List<DateTime> calls = <DateTime>[];
  final List<DateTime> retryCalls = <DateTime>[];

  int get loadCount => calls.length;

  int get retryCount => retryCalls.length;

  @override
  Future<AiAnalysisSnapshot> load({required DateTime now}) {
    calls.add(now);
    final Completer<AiAnalysisSnapshot> completer =
        Completer<AiAnalysisSnapshot>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<AiRetryResult> retry({required DateTime now}) {
    retryCalls.add(now);
    final Completer<AiRetryResult> completer = Completer<AiRetryResult>();
    pendingRetries.add(completer);
    return completer.future;
  }

  void complete(int index, AiAnalysisSnapshot snapshot) {
    if (!pending[index].isCompleted) pending[index].complete(snapshot);
  }

  void fail(int index, Object error) {
    if (!pending[index].isCompleted) pending[index].completeError(error);
  }

  void completeRetry(int index, AiRetryResult result) {
    if (!pendingRetries[index].isCompleted) {
      pendingRetries[index].complete(result);
    }
  }

  void failRetry(int index, Object error) {
    if (!pendingRetries[index].isCompleted) {
      pendingRetries[index].completeError(error);
    }
  }
}

AiTaskRecord taskRecord({
  required String id,
  required TaskStatus status,
  DateTime? dueAt,
  DateTime? startAt,
  String? title,
}) {
  return AiTaskRecord(
    id: id,
    title: title ?? '任务 $id',
    status: status,
    startAt: startAt,
    dueAt: dueAt,
  );
}

/// 东八区某日的时刻（取当日 09:00 +08:00 作为业务时刻）。
DateTime instantOn(AiDay day) => DateTime.utc(day.year, day.month, day.day, 1);

AiJournalRecord journalRecord(String id, AiDay day) =>
    AiJournalRecord(id: id, date: day);

/// 构造一份报告，三个字段分别给固定文本。
AiReport reportWith({
  AiDay? reportDate,
  String? portrait = '- 画像要点一\n- 画像要点二',
  String? recentAdvice = '- 近期建议要点一\n- 近期建议要点二',
  String? careerAdvice = '- 职业规划要点一\n- 职业规划要点二',
}) {
  return AiReport(
    reportDate: reportDate ?? kReportDay,
    portrait: portrait,
    recentAdvice: recentAdvice,
    careerAdvice: careerAdvice,
  );
}

AiGenerationState _inferGenerationState({
  required AiReport? report,
  required AiGenerationFailure? generationFailure,
  AiGenerationState? generationState,
}) {
  if (generationState != null) return generationState;
  if (generationFailure != null) return AiGenerationState.failed;
  if (report != null) return AiGenerationState.succeeded;
  return AiGenerationState.absent;
}

AiAnalysisSnapshot snapshotWith({
  List<AiTaskRecord> tasks = const <AiTaskRecord>[],
  List<AiJournalRecord> journals = const <AiJournalRecord>[],
  AiReport? report,
  AiGenerationFailure? generationFailure,
  AiGenerationState? generationState,
  bool canRetry = false,
}) {
  return AiAnalysisSnapshot(
    tasks: tasks,
    journals: journals,
    report: report,
    generationFailure: generationFailure,
    generationState: _inferGenerationState(
      report: report,
      generationFailure: generationFailure,
      generationState: generationState,
    ),
    canRetry: canRetry,
  );
}

AiRetryResult retryResultWith({
  AiReport? report,
  AiGenerationFailure? generationFailure,
  AiGenerationState? generationState,
  bool canRetry = false,
}) {
  return AiRetryResult(
    report: report,
    generationFailure: generationFailure,
    generationState: _inferGenerationState(
      report: report,
      generationFailure: generationFailure,
      generationState: generationState,
    ),
    canRetry: canRetry,
  );
}

/// 断言用的稳定失败类型（避免测试里各写一套判断）。
///
/// 失败一律用两端共用的 [AppFailure]：页面不另立异常类型。
Matcher isFailureOfKind(FailureKind kind) => isA<AppFailure>().having(
  (AppFailure failure) => failure.kind,
  'kind',
  kind,
);
