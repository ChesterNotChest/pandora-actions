import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../daily_plan_models.dart';
import '../daily_plans_repository.dart';

/// 使用生成客户端读写当前会话的每日事项；归属只由服务端 Bearer 判定。
class DailyPlansApiRepository implements DailyPlansRepository {
  DailyPlansApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;
  final BusinessTime time;

  @override
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      final raw = await api.invoke(
        (client, authorization) => client.apiDailyItemsGet(
          authorization: authorization,
          startTimeFrom: time.instantToApi(start),
          startTimeTo: time.instantToApi(end),
        ),
      );
      return List<DailyPlan>.unmodifiable(
        FieldApiMapping.decodeList<gen.DailyItemView>(
          raw,
          gen.DailyItemView.fromJson,
          '每日事项',
        ).map(_plan),
      );
    } catch (error) {
      throw DailyPlansFailure.from(FieldApiMapping.failure(error));
    }
  }

  @override
  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
    DateTime? endInstant,
  }) async {
    try {
      final raw = await api.invoke(
        (client, authorization) => client.apiDailyItemsPost(
          authorization: authorization,
          body: gen.DailyItemCreateRequest(
            content: content,
            startTime: startInstant.toUtc(),
            endTime: (endInstant ?? startInstant).toUtc(),
          ),
        ),
      );
      return _decode(raw);
    } catch (error) {
      throw DailyPlansFailure.from(FieldApiMapping.failure(error));
    }
  }

  @override
  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  }) async {
    try {
      final raw = await api.invoke(
        (client, authorization) => client.apiDailyItemsIdPatch(
          authorization: authorization,
          id: id,
          body: gen.DailyItemEditRequest(
            content: content,
            startTime: startInstant?.toUtc(),
            endTime: endInstant?.toUtc(),
          ),
        ),
      );
      return _decode(raw);
    } catch (error) {
      throw DailyPlansFailure.from(FieldApiMapping.failure(error));
    }
  }

  @override
  Future<void> delete(int id) async {
    try {
      await api.invoke(
        (client, authorization) =>
            client.apiDailyItemsIdDelete(authorization: authorization, id: id),
      );
    } catch (error) {
      throw DailyPlansFailure.from(FieldApiMapping.failure(error));
    }
  }

  DailyPlan _decode(Object? raw) => _plan(
    FieldApiMapping.decode<gen.DailyItemView>(
      raw,
      gen.DailyItemView.fromJson,
      '每日事项',
    ),
  );

  DailyPlan _plan(gen.DailyItemView item) {
    final id = item.id;
    final content = item.content;
    final instant = item.startTime;
    final end = item.endTime;
    if (id == null ||
        id <= 0 ||
        content == null ||
        content.trim().isEmpty ||
        instant == null ||
        !instant.isUtc ||
        instant.microsecond != 0 ||
        end == null ||
        !end.isUtc ||
        end.microsecond != 0 ||
        end.isBefore(instant)) {
      throw AppFailure.malformedResponse(
        developerDetail: '每日事项缺少有效 id/content 或合法的 UTC 起止时刻。',
      );
    }
    return DailyPlan(
      id: id,
      content: content,
      startInstant: instant,
      endInstant: end,
    );
  }
}
