import 'dart:typed_data';

import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../profile_models.dart';
import '../profile_repository.dart';

/// “我的”页对现有后端 controller 的真实适配器。
///
/// 已连接：本人资料读取/修改、本人改密、本人当月日志读取（活跃度来源）。
///
/// 工作量与 AI 页面一致，按本人关联任务的截止月份统计已完成任务。
class ProfileApiRepository implements ProfileRepository {
  ProfileApiRepository(this.api, {AvatarRepository? avatars})
    : _avatars = avatars ?? const UnavailableAvatarRepository();

  final FieldApi api;
  final AvatarRepository _avatars;

  @override
  Future<ProfileUser> readOwnProfile() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiProfileGet(authorization: authorization),
      );
      return _profile(
        FieldApiMapping.decode<gen.Detail>(raw, gen.Detail.fromJson, 'profile'),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<ProfileUser> updateOwnProfile(ProfileDraft draft) async {
    try {
      // 电话、邮箱与 MBTI 以空串清除；姓名、身份证号、职位与生日不在本人改
      // 资料形状里 —— 只有管理员能改。
      // 不能再用 cleanText/normalizedMbti 把留空转成 null —— 后端把 null 视为
      // 「不修改」，那样会让清空动作静默变成保留。
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiProfilePut(
          authorization: authorization,
          body: gen.SelfUpdateRequest(
            email: draft.email.trim(),
            phone: draft.phone.trim(),
            mbti: draft.normalizedMbti ?? '',
          ),
        ),
      );
      return _profile(
        FieldApiMapping.decode<gen.Detail>(
          raw,
          gen.Detail.fromJson,
          'profile 更新结果',
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<Uint8List> uploadOwnAvatar(Uint8List bytes) async {
    try {
      return await _avatars.uploadOwn(bytes);
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> changeOwnPassword(ProfilePasswordChange change) async {
    try {
      await api.invoke(
        (client, authorization) => client.apiProfilePasswordPut(
          authorization: authorization,
          body: gen.ChangePasswordRequest(
            currentPassword: change.currentPassword,
            newPassword: change.newPassword,
          ),
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<ProfileMonthlyStats> readMonthlyStats(ProfileMonth month) async {
    try {
      final int creatorId = FieldApiMapping.requireUserId(api);
      final String start = BusinessTime.defaults.dateToApi(month.firstDay);
      final String end = BusinessTime.defaults.dateToApi(month.lastDay);
      final Set<int> days = <int>{};
      final Set<String> referencedTaskIds = <String>{};
      for (int page = 0; page < 100; page++) {
        final Object? raw = await api.invoke(
          (client, authorization) => client.apiJournalsGet(
            authorization: authorization,
            creatorId: creatorId,
            start: start,
            end: end,
            page: page,
            size: 100,
          ),
        );
        final Map<String, dynamic> data = FieldApiMapping.mapOf(
          raw,
          'profile 月度统计日志分页',
        );
        final List<gen.JournalView> items =
            FieldApiMapping.decodeItems<gen.JournalView>(
              data,
              gen.JournalView.fromJson,
              'profile 月度统计日志',
            );
        for (final gen.JournalView journal in items) {
          final DateTime? date = journal.date;
          if (date != null &&
              date.year == month.year &&
              date.month == month.month) {
            days.add(date.day);
          }
        }
        if (FieldApiMapping.lastOf(data['last'], 'journals.last')) {
          referencedTaskIds.addAll(await _completedTaskIds(month));
          return ProfileMonthlyStats.of(
            month: month,
            savedDays: days,
            referencedTaskIds: referencedTaskIds,
          );
        }
      }
      throw AppFailure.backendUnavailable(
        message: '本月日志较多，暂时无法完整统计。',
        developerDetail: '月度日志超过 100 页仍未到末页。',
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<Set<String>> _completedTaskIds(ProfileMonth month) async {
    final Set<String> result = <String>{};
    final Set<String> seen = <String>{};
    final BusinessTime time = BusinessTime.fromEnvironment();
    for (int page = 0; page < 100; page++) {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedCandidatesGet(
          authorization: authorization,
          page: page,
          size: 100,
        ),
      );
      final data = FieldApiMapping.mapOf(raw, 'profile 本人关联任务分页');
      final items = FieldApiMapping.decodeItems<gen.TaskSummaryResponse>(
        data,
        gen.TaskSummaryResponse.fromJson,
        'profile 本人关联任务',
      );
      for (final task in items) {
        final id = FieldApiMapping.idOf(task.id, 'profile 任务 id');
        if (!seen.add(id)) continue;
        final status = FieldApiMapping.taskStatus(task.status);
        if (status == null) {
          throw AppFailure.malformedResponse(
            developerDetail: 'profile 遇到未知任务状态 ${task.status?.value}。',
          );
        }
        final due = task.endTime == null
            ? null
            : time.parseInstant(task.endTime!);
        if (status == TaskStatus.closed &&
            due != null &&
            due.year == month.year &&
            due.month == month.month) {
          result.add(id);
        }
      }
      if (FieldApiMapping.lastOf(
        data['last'],
        'tasks/assigned/candidates.last',
      )) {
        return result;
      }
    }
    throw AppFailure.backendUnavailable(message: '本人任务较多，暂时无法完整统计。');
  }

  ProfileUser _profile(gen.Detail detail) {
    final int? userId = detail.userId;
    if (userId == null) {
      throw AppFailure.malformedResponse(developerDetail: 'profile 缺少 userId。');
    }
    return ProfileUser(
      id: '$userId',
      name: detail.realName ?? '',
      idCard: FieldApiMapping.cleanText(detail.idCard),
      email: FieldApiMapping.cleanText(detail.email),
      birthday: _dateOnly(detail.birthday),
      positionName: FieldApiMapping.cleanText(detail.position),
      phone: FieldApiMapping.cleanText(detail.phone),
      mbti: FieldApiMapping.cleanText(detail.mbti),
      // 在职天数直接消费后端派生产物，不在客户端按生日/创建时间换算。
      employmentDays: detail.employmentDays,
      employmentDuration: detail.employmentDuration,
    );
  }

  /// 生日只有日历日语义：契约以 `yyyy-MM-dd` 传输，页面也只比较年月日。
  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);

  ProfileFailure _failure(Object error) {
    if (error is ProfileFailure) return error;
    final AppFailure failure = FieldApiMapping.failure(error);
    final ProfileFailureKind kind = switch (failure.kind) {
      FailureKind.unauthorized => ProfileFailureKind.unauthenticated,
      FailureKind.forbidden => ProfileFailureKind.forbidden,
      FailureKind.notFound => ProfileFailureKind.notFound,
      FailureKind.conflict => ProfileFailureKind.conflict,
      FailureKind.validation => ProfileFailureKind.validation,
      FailureKind.rateLimited => ProfileFailureKind.rateLimited,
      FailureKind.network || FailureKind.timeout => ProfileFailureKind.network,
      FailureKind.server => ProfileFailureKind.server,
      _ => ProfileFailureKind.unknown,
    };
    final Map<String, String> fieldErrors = <String, String>{};
    final Map<String, String> messages = failure.fields.isNotEmpty
        ? failure.fields
        : <String, String>{
            if (failure.fieldName != null)
              failure.fieldName!: failure.fieldUserMessage,
          };
    for (final MapEntry<String, String> entry in messages.entries) {
      // 本人可写字段与契约字段同名，不需要改名；`realName` / `idCard` 已没有
      // 写路径，服务端即使提到它们也没有对应表单字段，按原键忽略。
      fieldErrors[entry.key] = entry.value;
    }
    return ProfileFailure(
      kind,
      message: failure.fieldUserMessage,
      fieldErrors: fieldErrors,
    );
  }
}
