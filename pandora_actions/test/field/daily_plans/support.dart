import 'dart:async';

import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_controller.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_repository.dart';

const BusinessTime testBusinessTime = BusinessTime(Duration(hours: 8));
final DateTime testNow = DateTime.utc(2026, 11, 5, 2);

DateTime testInstant(
  int year,
  int month,
  int day,
  int hour,
  int minute, [
  int second = 0,
  int millisecond = 0,
]) => testBusinessTime.toInstant(
  DateTime.utc(year, month, day, hour, minute, second, millisecond),
);

DailyPlan testPlan(int id, DateTime startWall, {String? content}) => DailyPlan(
  id: id,
  content: content ?? '事项 $id',
  startInstant: testBusinessTime.toInstant(startWall),
);

class FakeDailyPlansRepository implements DailyPlansRepository {
  FakeDailyPlansRepository({Iterable<DailyPlan> plans = const <DailyPlan>[]})
    : plans = List<DailyPlan>.of(plans);

  List<DailyPlan> plans;
  final List<({DateTime start, DateTime end})> reads =
      <({DateTime start, DateTime end})>[];
  final List<({String content, DateTime startInstant})> creates =
      <({String content, DateTime startInstant})>[];
  final List<({int id, String? content, DateTime? startInstant})> updates =
      <({int id, String? content, DateTime? startInstant})>[];
  final List<int> deletes = <int>[];

  Future<List<DailyPlan>> Function(DateTime start, DateTime end)? onRead;
  Future<DailyPlan> Function(String content, DateTime startInstant)? onCreate;
  Future<DailyPlan> Function(int id, String? content, DateTime? startInstant)?
  onUpdate;
  Future<void> Function(int id)? onDelete;
  int _nextId = 1000;

  @override
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  }) {
    reads.add((start: start, end: end));
    final handler = onRead;
    if (handler != null) return handler(start, end);
    return Future<List<DailyPlan>>.value(
      plans
          .where(
            (DailyPlan plan) =>
                !plan.endInstant.isBefore(start) &&
                plan.startInstant.isBefore(end),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
    DateTime? endInstant,
  }) {
    creates.add((content: content, startInstant: startInstant));
    final handler = onCreate;
    if (handler != null) return handler(content, startInstant);
    final DailyPlan plan = DailyPlan(
      id: _nextId++,
      content: content,
      startInstant: startInstant,
      endInstant: endInstant,
    );
    plans.add(plan);
    return Future<DailyPlan>.value(plan);
  }

  @override
  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  }) {
    updates.add((id: id, content: content, startInstant: startInstant));
    final handler = onUpdate;
    if (handler != null) return handler(id, content, startInstant);
    final int index = plans.indexWhere((DailyPlan plan) => plan.id == id);
    if (index < 0) {
      return Future<DailyPlan>.error(
        const DailyPlansFailure(
          DailyPlansFailureKind.notFound,
          '事项已不存在，可能已被删除。',
        ),
      );
    }
    final DailyPlan next = plans[index].copyWith(
      content: content,
      startInstant: startInstant,
      endInstant: endInstant,
    );
    plans[index] = next;
    return Future<DailyPlan>.value(next);
  }

  @override
  Future<void> delete(int id) {
    deletes.add(id);
    final handler = onDelete;
    if (handler != null) return handler(id);
    plans.removeWhere((DailyPlan plan) => plan.id == id);
    return Future<void>.value();
  }
}

DailyPlansController testController({
  FakeDailyPlansRepository? repository,
  String? sessionKey = 'user-a',
  DateTime Function()? now,
  BusinessTime time = testBusinessTime,
}) => DailyPlansController(
  repository: repository ?? FakeDailyPlansRepository(),
  businessTime: time,
  sessionKey: sessionKey,
  now: now ?? () => testNow,
);

DailyPlanDraft draftFor(DateTime date, {String content = '内容'}) =>
    DailyPlanDraft(content: content, businessDate: date);
