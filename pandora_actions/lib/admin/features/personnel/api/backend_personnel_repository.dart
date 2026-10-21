import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../personnel_models.dart';
import '../personnel_repository.dart';

/// 人员生命周期的真实适配器。
///
/// 后端契约要点（`backend--user`）：
/// - 录入必须有登录名（唯一身份），初始密码由服务端生成并只在本次响应中交付；
/// - 资料变更请求没有密码字段，也不接受登录名改写；
/// - 离职是 `DISABLED` 状态，不物理删除；
/// - 重置密码是独立端点，返回一次性新密码。
///
/// 列表接口支持 `keyword`、`status`（`ENABLED`/`DISABLED`/`ALL`）与服务端分页。
///
/// - 每个 offset/limit 只映射为**一次** `apiUsersGet`；关键词只做首尾空白
///   裁剪后原样提交，状态直接提交 `ALL`/`ENABLED`/`DISABLED`；
/// - 匹配、排序、`total` 与末页判据全部来自该次服务端响应的同源查询；
///   客户端不按字段过滤，不按状态分组读取后拼接，也不逐页重排。
class BackendAdminPersonnelRepository implements AdminPersonnelRepository {
  BackendAdminPersonnelRepository(this._context);

  final AdminApiContext _context;

  @override
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  }) async {
    try {
      if (offset < 0 || limit < 1) {
        throw const PersonnelFailure(
          PersonnelFailureKind.validationFailed,
          message: '分页参数不合法。',
        );
      }
      final window = PageWindow.fromOffset(offset, limit);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersGet(
          authorization: authorization,
          page: window.page,
          size: window.size,
          status: _statusParam(query.status),
          keyword: query.normalizedKeyword,
        ),
      );
      final page = PageResultSummary.fromJson(asJsonMap(data));
      final last = page.last;
      if (last == null) {
        throw _malformed('人员列表缺少末页标记。');
      }
      final summaries = page.items ?? const <Summary>[];
      final visible = window.skip >= summaries.length
          ? const <Summary>[]
          : summaries.skip(window.skip).toList(growable: false);
      return PersonnelSlice(
        items: List<Personnel>.unmodifiable(<Personnel>[
          for (final item in visible) _personFromSummary(item),
        ]),
        hasMore: !last,
        total: page.total,
      );
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<Personnel> loadPersonnel(String userId) async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersUserIdGet(
          authorization: authorization,
          userId: _id(userId),
        ),
      );
      return _personFromDetail(Detail.fromJson(asJsonMap(data)));
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<PersonnelCreation> createPersonnel(PersonnelDraft draft) async {
    final username = draft.username.trim();
    if (username.isEmpty) {
      throw const PersonnelFailure(
        PersonnelFailureKind.validationFailed,
        fieldErrors: <PersonnelField, String>{
          PersonnelField.username: '请填写登录名。',
        },
      );
    }
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersPost(
          authorization: authorization,
          body: CreateRequest(
            username: username,
            realName: draft.name.trim(),
            age: draft.age,
            position: draft.position.label,
            phone: draft.phone,
            mbti: draft.mbti?.label,
          ),
        ),
      );
      final delivered = InitialPasswordDelivered.fromJson(asJsonMap(data));
      final userId = requireInt(delivered.userId, label: '用户标识');
      final password = delivered.initialPassword;
      if (password == null || password.trim().isEmpty) {
        throw const PersonnelFailure(
          PersonnelFailureKind.internalError,
          message: '未能取得初始密码。请刷新人员列表确认；如已创建，请重置密码后交付。',
        );
      }
      final created = Personnel(
        id: '$userId',
        username: (delivered.username ?? username).trim(),
        name: draft.name.trim(),
        age: draft.age,
        position: draft.position,
        phone: draft.phone,
        mbti: draft.mbti,
        status: PersonnelStatus.active,
      );
      _context.users.invalidate();
      return PersonnelCreation(
        personnel: created,
        credential: OneTimeCredential(userId: '$userId', password: password),
      );
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<Personnel> updatePersonnel({
    required String userId,
    required PersonnelDraft draft,
  }) async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersUserIdPut(
          authorization: authorization,
          userId: _id(userId),
          body: UpdateRequest(
            realName: draft.name.trim(),
            // 年龄 null 表示保留原值（Q-117）：年龄没有清除语义，也不造 0 哨兵。
            age: draft.age,
            position: draft.position.label,
            // 服务端以 null 表示「不修改」，因此清除电话/MBTI 必须发空串。
            phone: draft.phone.trim(),
            mbti: draft.mbti?.label ?? '',
          ),
        ),
      );
      final updated = _personFromDetail(Detail.fromJson(asJsonMap(data)));
      _context.users.invalidate();
      return updated;
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<Personnel> disablePersonnel(String userId) async {
    try {
      final before = await loadPersonnel(userId);
      await _context.api.invoke(
        (client, authorization) => client.apiUsersUserIdDisablePost(
          authorization: authorization,
          userId: _id(userId),
        ),
      );
      _context.users.invalidate();
      return before.copyWith(status: PersonnelStatus.disabled);
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<OneTimeCredential> resetPersonnelPassword(String userId) async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersUserIdPasswordResetPost(
          authorization: authorization,
          userId: _id(userId),
        ),
      );
      final delivered = InitialPasswordDelivered.fromJson(asJsonMap(data));
      final id = requireInt(delivered.userId, label: '用户标识');
      final password = delivered.initialPassword;
      if (password == null || password.trim().isEmpty) {
        throw const PersonnelFailure(
          PersonnelFailureKind.internalError,
          message: '未能取得新密码。请重试；旧密码可能已失效。',
        );
      }
      return OneTimeCredential(userId: '$id', password: password);
    } on PersonnelFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  Personnel _personFromSummary(Summary summary) {
    final id = requireInt(summary.userId, label: '用户标识');
    final position = PositionName.tryParse(summary.position);
    if (position == null) {
      throw _malformed('人员 $id 的职位缺失或无法识别。');
    }
    final status = PersonnelStatus.tryParse(summary.status);
    if (status == null) {
      throw _malformed('人员 $id 的状态缺失或无法识别。');
    }
    return Personnel(
      id: '$id',
      username: (summary.username ?? '').trim(),
      name: _displayName(summary.realName, summary.username, id),
      age: summary.age,
      position: position,
      phone: (summary.phone ?? '').trim(),
      mbti: MbtiType.tryParse(summary.mbti),
      status: status,
    );
  }

  Personnel _personFromDetail(Detail detail) {
    final id = requireInt(detail.userId, label: '用户标识');
    final position = PositionName.tryParse(detail.position);
    if (position == null) {
      throw _malformed('人员 $id 的职位缺失或无法识别。');
    }
    final status = PersonnelStatus.tryParse(detail.status);
    if (status == null) {
      throw _malformed('人员 $id 的状态缺失或无法识别。');
    }
    return Personnel(
      id: '$id',
      username: (detail.username ?? '').trim(),
      name: _displayName(detail.realName, detail.username, id),
      age: detail.age,
      position: position,
      phone: (detail.phone ?? '').trim(),
      mbti: MbtiType.tryParse(detail.mbti),
      status: status,
    );
  }

  static String _displayName(String? realName, String? username, int id) {
    final name = (realName ?? '').trim();
    if (name.isNotEmpty) return name;
    final account = (username ?? '').trim();
    return account.isNotEmpty ? account : '$id';
  }

  static String _statusParam(PersonnelStatusFilter filter) {
    switch (filter) {
      case PersonnelStatusFilter.all:
        return 'ALL';
      case PersonnelStatusFilter.active:
        return 'ENABLED';
      case PersonnelStatusFilter.disabled:
        return 'DISABLED';
    }
  }

  int _id(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw const PersonnelFailure(PersonnelFailureKind.notFound);
    }
    return parsed;
  }

  PersonnelFailure _malformed(String message) =>
      const PersonnelFailure(PersonnelFailureKind.internalError);

  PersonnelFailure _mapFailure(Object error) {
    if (error is PersonnelFailure) return error;
    if (error is! AppFailure) {
      return const PersonnelFailure(PersonnelFailureKind.internalError);
    }
    final kind = switch (error.kind) {
      FailureKind.backendUnavailable => PersonnelFailureKind.backendUnavailable,
      FailureKind.network => PersonnelFailureKind.internalError,
      FailureKind.timeout => PersonnelFailureKind.timeout,
      FailureKind.unauthorized => PersonnelFailureKind.unauthenticated,
      FailureKind.admissionDenied => PersonnelFailureKind.admissionDenied,
      FailureKind.admissionUnavailable => PersonnelFailureKind.admissionDenied,
      FailureKind.forbidden => PersonnelFailureKind.forbidden,
      FailureKind.notFound => PersonnelFailureKind.notFound,
      FailureKind.validation ||
      FailureKind.malformedResponse => PersonnelFailureKind.validationFailed,
      FailureKind.conflict => PersonnelFailureKind.stateConflict,
      FailureKind.rateLimited => PersonnelFailureKind.rateLimited,
      FailureKind.server => PersonnelFailureKind.internalError,
      FailureKind.cancelled => PersonnelFailureKind.cancelled,
      FailureKind.storage ||
      FailureKind.busy ||
      FailureKind.unknown => PersonnelFailureKind.internalError,
    };
    final field = _fieldOf(error.fieldName);
    return PersonnelFailure(
      kind,
      message: error.userMessage,
      fieldErrors: field == null
          ? const <PersonnelField, String>{}
          : <PersonnelField, String>{field: error.userMessage},
    );
  }

  PersonnelField? _fieldOf(String? name) {
    switch (name) {
      case 'username':
        return PersonnelField.username;
      case 'realName':
      case 'name':
        return PersonnelField.name;
      case 'age':
        return PersonnelField.age;
      case 'position':
        return PersonnelField.position;
      case 'phone':
        return PersonnelField.phone;
      case 'mbti':
        return PersonnelField.mbti;
      default:
        return null;
    }
  }
}
