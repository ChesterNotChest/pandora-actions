import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../journal/api/journal_content_codec.dart';
import '../profile_models.dart';
import '../profile_repository.dart';

/// “我的”页对现有后端 controller 的真实适配器。
///
/// 已连接：本人资料读取/修改、本人改密、本人当月日志读取（活跃度来源）。
///
/// 工作量来自本月日志原文中由 [JournalContentCodec] 保存的用户主动引用；
/// 同一任务去重，不读取也不伪造服务端日志-任务关系。
class ProfileApiRepository implements ProfileRepository {
  ProfileApiRepository(this.api);

  final FieldApi api;
  ProfileUser? _cachedProfile;

  @override
  Future<ProfileUser> readOwnProfile() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiProfileGet(authorization: authorization),
      );
      final ProfileUser user = _profile(
        FieldApiMapping.decode<gen.Detail>(raw, gen.Detail.fromJson, 'profile'),
      );
      _cachedProfile = user;
      return user;
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<ProfileUser> updateOwnProfile(ProfileDraft draft) async {
    try {
      final ProfileUser current = _cachedProfile ?? await readOwnProfile();
      final Map<String, String> clearingErrors = <String, String>{
        if (current.age != null && draft.ageText.trim().isEmpty)
          'age': '当前后端暂不支持清空已填写的年龄，请保留原值或填写新值。',
        if ((current.phone ?? '').isNotEmpty && draft.phone.trim().isEmpty)
          'phone': '当前后端暂不支持清空已填写的电话，请保留原值或填写新值。',
        if ((current.mbti ?? '').isNotEmpty && draft.mbti.trim().isEmpty)
          'mbti': '当前后端暂不支持清空已填写的 MBTI，请保留原值或填写新值。',
      };
      if (clearingErrors.isNotEmpty) {
        throw ProfileFailure(
          ProfileFailureKind.validation,
          message: '服务端当前不支持清空已填写的可选资料字段。',
          fieldErrors: clearingErrors,
        );
      }
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiProfilePut(
          authorization: authorization,
          body: gen.SelfUpdateRequest(
            realName: draft.name.trim(),
            age: draft.age,
            phone: FieldApiMapping.cleanText(draft.phone),
            mbti: draft.normalizedMbti,
          ),
        ),
      );
      final ProfileUser updated = _profile(
        FieldApiMapping.decode<gen.Detail>(
          raw,
          gen.Detail.fromJson,
          'profile 更新结果',
        ),
      );
      _cachedProfile = updated;
      return updated;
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
      final String start = FieldApiMapping.isoDate(month.firstDay);
      final String end = FieldApiMapping.isoDate(month.lastDay);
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
            referencedTaskIds.addAll(
              JournalContentCodec.decode(journal.content ?? '').references
                  .map((ref) => ref.taskId),
            );
          }
        }
        if (FieldApiMapping.lastOf(data['last'], 'journals.last')) {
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

  ProfileUser _profile(gen.Detail detail) {
    final int? userId = detail.userId;
    if (userId == null) {
      throw AppFailure.malformedResponse(developerDetail: 'profile 缺少 userId。');
    }
    return ProfileUser(
      id: '$userId',
      name: detail.realName ?? '',
      age: detail.age,
      positionName: FieldApiMapping.cleanText(detail.position),
      phone: FieldApiMapping.cleanText(detail.phone),
      mbti: FieldApiMapping.cleanText(detail.mbti),
    );
  }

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
      final String mapped = switch (entry.key) {
        'realName' => 'name',
        'currentPassword' || 'newPassword' || 'confirmPassword' => entry.key,
        _ => entry.key,
      };
      fieldErrors[mapped] = entry.value;
    }
    return ProfileFailure(
      kind,
      message: failure.fieldUserMessage,
      fieldErrors: fieldErrors,
    );
  }
}
