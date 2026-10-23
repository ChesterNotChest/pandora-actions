import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../features/annotations/annotation_repository.dart';
import 'field_api.dart';

import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;

/// 员工端 API 适配器的共享映射工具。
///
/// 共享 `BackendApi.invoke` 只返回普通 JSON（Map/List/primitive/null）。
/// 生成 DTO 的 `fromJson` 只在各适配器里对 JSON 做一次显式转换；绝不把
/// “不是 DTO”的条目静默过滤成空列表。
class FieldApiMapping {
  const FieldApiMapping._();

  /// 首个有效标签的颜色与名称，必须来自同一个 `TagView`。
  ///
  /// 颜色规则与既有 [firstTagHex] 一致：取标签列表第一项并要求合法十六进制
  /// 颜色；名称取该项的 `content`，去除首尾空白后为空则返回 `null`。调用方
  /// 不得分别读取颜色和名称，避免把第二个标签的名称配到第一个标签的颜色上。
  static ({String colorHex, String? name})? firstTagColorAndName(
    List<gen.TagView>? tags,
  ) {
    if (tags == null || tags.isEmpty) return null;
    final gen.TagView tag = tags.first;
    final String? hex = tag.colorTagHex;
    if (hex == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      throw AppFailure.malformedResponse(developerDetail: '首个标签缺少合法颜色');
    }
    return (colorHex: hex, name: cleanText(tag.content));
  }

  static List<TagLabel> tagLabels(List<gen.TagView>? tags) => [
    for (final tag in tags ?? <gen.TagView>[])
      if (tag.tagId != null &&
          tag.content != null &&
          RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(tag.colorTagHex ?? ''))
        TagLabel(tag.tagId!, tag.content!, tag.colorTagHex!)
      else
        throw AppFailure.malformedResponse(developerDetail: '标签字段不完整'),
  ];

  static String? firstTagHex(List<gen.TagView>? tags) =>
      firstTagColorAndName(tags)?.colorHex;

  /// 共享层当前用户 id。缺失或不是后端 64 位整数时明确失败，绝不把
  /// 0、1 或“当前用户”猜成某个账号。
  static int requireUserId(FieldApi api) {
    final String? raw = api.currentUserId;
    final int? parsed = raw == null ? null : int.tryParse(raw);
    if (parsed == null || parsed <= 0) {
      throw AppFailure.unauthorized(
        message: '登录状态已失效，请重新登录。',
        developerDetail:
            'FieldApi.currentUserId=${raw ?? '<null>'}，无法按契约读取本人数据。',
      );
    }
    return parsed;
  }

  /// 业务当日（`PANDORA_TIME_ZONE`，默认 `+08:00`，日期值）。
  ///
  /// 新代码应使用注入的 [BusinessTime]；这里保留静态入口供兼容调用，语义与
  /// 编译期配置一致，绝不读取主机时区。
  static DateTime businessToday([DateTime? now]) =>
      BusinessTime.fromEnvironment().dateOfInstant(now ?? DateTime.now());

  /// 后端 `LocalDate` 查询参数：`YYYY-MM-DD`（只取组件，不做 UTC 偏移）。
  static String isoDate(DateTime date) => BusinessTime.defaults.dateToApi(date);

  /// 后端 `YearMonth` 查询参数：`YYYY-MM`。
  static String yearMonth(DateTime date) =>
      BusinessTime.defaults.yearMonthToApi(date);

  /// 把生成的枚举/字符串状态映射到页面四状态；未知值返回 null。
  static TaskStatus? taskStatus(Object? raw) {
    final Object? value = switch (raw) {
      TaskSummaryResponseStatus status => status.value,
      TaskDetailResponseStatus status => status.value,
      _ => raw,
    };
    return TaskStatus.tryParse(value);
  }

  static String idOf(int? value, String field) {
    if (value == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '后端响应缺少 $field，无法定位资源。',
      );
    }
    return '$value';
  }

  /// `PageResult.last` 是显式末页判据。缺失时不拿“本页条数”猜。
  static bool lastOf(Object? raw, String field) {
    if (raw is! bool) {
      throw AppFailure.malformedResponse(
        developerDetail: '后端分页响应缺少布尔字段 $field。',
      );
    }
    return raw;
  }

  static int? intOrNull(Object? raw) => raw is num ? raw.toInt() : null;

  static String? stringOrNull(Object? raw) {
    if (raw == null) return null;
    return raw is String ? raw : '$raw';
  }

  /// 后端时刻字段 → 业务墙钟；缺失返回 null，形状错误明确失败。
  static DateTime? dateTimeOrNull(Object? raw, BusinessTime time) {
    if (raw == null) return null;
    return time.parseInstant(raw);
  }

  /// 后端 0 基分页：领域 offset 必须正好落在页边界上。
  static int pageOfOffset(int offset, int limit) {
    if (offset < 0 || limit <= 0 || offset % limit != 0) {
      throw AppFailure.malformedResponse(
        developerDetail: '非法分页：offset=$offset, limit=$limit。',
      );
    }
    return offset ~/ limit;
  }

  static AppFailure failure(Object error) =>
      error is AppFailure ? error : AppFailure.from(error);

  static String? cleanText(String? value) {
    final String? text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  /// 严格把普通 JSON 转成 Map；类型不对明确报 malformedResponse。
  static Map<String, dynamic> mapOf(Object? raw, String what) {
    if (raw is! Map) {
      throw AppFailure.malformedResponse(
        developerDetail: '$what 不是 JSON 对象（实际 ${raw.runtimeType}）。',
      );
    }
    return <String, dynamic>{
      for (final MapEntry<dynamic, dynamic> entry in raw.entries)
        entry.key.toString(): entry.value,
    };
  }

  /// 严格把普通 JSON 转成 List；类型不对明确报 malformedResponse。
  static List<dynamic> listOf(Object? raw, String what) {
    if (raw is! List) {
      throw AppFailure.malformedResponse(
        developerDetail: '$what 不是 JSON 数组（实际 ${raw.runtimeType}）。',
      );
    }
    return List<dynamic>.unmodifiable(raw);
  }

  /// 用生成 DTO 的 `fromJson` 解析一份 JSON 对象。
  static T decode<T>(
    Object? raw,
    T Function(Map<String, dynamic>) fromJson,
    String what,
  ) {
    final Map<String, dynamic> map = mapOf(raw, what);
    try {
      return fromJson(map);
    } on Object catch (error, stackTrace) {
      throw AppFailure.malformedResponse(
        developerDetail: '$what 无法按生成 DTO 解析：$error',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// 逐项解析数组。任何一项形状不合契约都让整个读取失败，不跳过。
  static List<T> decodeList<T>(
    Object? raw,
    T Function(Map<String, dynamic>) fromJson,
    String what,
  ) {
    final List<dynamic> list = listOf(raw, what);
    return List<T>.unmodifiable(<T>[
      for (int index = 0; index < list.length; index++)
        decode<T>(list[index], fromJson, '$what[$index]'),
    ]);
  }

  /// 解析分页对象里的 `items` 数组。
  static List<T> decodeItems<T>(
    Map<String, dynamic> page,
    T Function(Map<String, dynamic>) fromJson,
    String what,
  ) {
    final Object? items = page['items'];
    if (items == null) {
      // 后端 PageResult 保证 items 非 null；缺失说明形状不合约，不能当空。
      throw AppFailure.malformedResponse(developerDetail: '$what 缺少 items 数组。');
    }
    return decodeList<T>(items, fromJson, '$what.items');
  }
}

extension FieldApiFailureMessage on AppFailure {
  /// 供页面领域失败携带的普通用户文案。禁止暴露状态码、code 或异常类名。
  String get fieldUserMessage => userMessage;
}
