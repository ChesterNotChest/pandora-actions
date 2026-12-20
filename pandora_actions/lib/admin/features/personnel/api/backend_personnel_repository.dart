import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../../api/admin_contract_api.dart';
import '../employee_contract_models.dart';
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
class BackendAdminPersonnelRepository
    implements
        AdminPersonnelRepository,
        PersonnelRootDirectoryRepository,
        PersonnelReinstatementRepository {
  BackendAdminPersonnelRepository(this._context);

  final AdminApiContext _context;

  @override
  Future<List<Personnel>> loadRootPersonnel() async {
    final users = await _context.users.loadAll(refresh: true);
    return [
      for (final user in users)
        if (user.isEnabled &&
            (PositionName.tryParse(user.positionName) == PositionName.admin ||
                PositionName.tryParse(user.positionName) ==
                    PositionName.founder))
          Personnel(
            id: '${user.id}',
            name: user.name,
            username: user.username,
            position: PositionName.tryParse(user.positionName)!,
            phone: '',
          ),
    ];
  }

  @override
  Future<PersonnelSlice> listPersonnel({
    required PersonnelQuery query,
    required int offset,
    required int limit,
  }) async {
    try {
      if (offset < 0 || limit < 1 || !query.isValid) {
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
          status: query.statuses.isEmpty ? _statusParam(query.status) : null,
          keyword: query.normalizedKeyword,
          realName: query.nameContains.trim().isEmpty
              ? null
              : query.nameContains.trim(),
          username: query.usernameContains.trim().isEmpty
              ? null
              : query.usernameContains.trim(),
          phone: query.phoneContains.trim().isEmpty
              ? null
              : query.phoneContains.trim(),
          positions: query.positions.isEmpty
              ? null
              : [
                  for (final position in PositionName.values)
                    if (query.positions.contains(position))
                      switch (position) {
                        PositionName.admin => 'ADMIN',
                        PositionName.founder => 'FOUNDER',
                        PositionName.departmentHead => 'DEPT_HEAD',
                        PositionName.teamLead => 'TEAM_LEAD',
                        PositionName.staff => 'STAFF',
                      },
                ],
          statuses: query.statuses.isEmpty
              ? null
              : [
                  for (final status in PersonnelStatus.values)
                    if (query.statuses.contains(status))
                      status == PersonnelStatus.active ? 'ENABLED' : 'DISABLED',
                ],
          sortBy: query.sortBy?.name,
          sortDirection: query.sortDirection?.name.toUpperCase(),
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
    final contract = draft.firstContract;
    if (contract == null) {
      throw const PersonnelFailure(
        PersonnelFailureKind.validationFailed,
        contractFieldErrors: <EmployeeContractField, String>{
          EmployeeContractField.attachment: '请先上传首份劳动合同 PDF。',
        },
      );
    }
    final receipt = contract.uploadReceipt?.trim() ?? '';
    final contractErrors = <EmployeeContractField, String>{};
    if (receipt.isEmpty) {
      contractErrors[EmployeeContractField.attachment] = '请先上传首份劳动合同 PDF。';
    }
    if (contract.contractNo.trim().isEmpty) {
      contractErrors[EmployeeContractField.contractNo] = '合同编号不能为空。';
    }
    if (contract.termType == null) {
      contractErrors[EmployeeContractField.termType] = '请选择期限类型。';
    }
    if (contract.signedOn == null) {
      contractErrors[EmployeeContractField.signedOn] = '请选择签订日期。';
    }
    if (contract.startsOn == null) {
      contractErrors[EmployeeContractField.startsOn] = '请选择开始日期。';
    }
    if (contract.termType == EmployeeContractTermType.fixed) {
      if (contract.endsOn == null) {
        contractErrors[EmployeeContractField.endsOn] = '固定期限请选择结束日期。';
      } else if (contract.startsOn != null &&
          contract.endsOn!.isBefore(contract.startsOn!)) {
        contractErrors[EmployeeContractField.endsOn] = '结束日期不能早于开始日期。';
      }
    }
    final salary = _normalizeSalary(contract.salary);
    if (salary == null) {
      contractErrors[EmployeeContractField.salary] =
          '月薪必须大于 0，最多 16 位整数和 2 位小数。';
    }
    if (contractErrors.isNotEmpty) {
      throw PersonnelFailure(
        PersonnelFailureKind.validationFailed,
        contractFieldErrors: Map.unmodifiable(contractErrors),
      );
    }
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiUsersPost(
          authorization: authorization,
          body: CreateRequest(
            username: username,
            realName: draft.name.trim(),
            // 身份证号由表单按必填校验，保留规范化后的文本。
            idCard: draft.idCard.trim(),
            email: draft.email.trim(),
            // 生日只能从身份证推导，写入请求不提交独立 birthday。
            // 职位由组织任命派生，资料写入口不再提交 position。
            phone: draft.phone,
            mbti: draft.mbti?.label,
            contract: EmployeeContractCreateRequest(
              contractNo: contract.contractNo.trim(),
              termType: contract.termType!.wireName,
              signedOn: contract.signedOn!,
              startsOn: contract.startsOn!,
              endsOn: contract.termType == EmployeeContractTermType.indefinite
                  ? null
                  : contract.endsOn,
              salary: salary!,
              uploadReceipt: receipt,
            ),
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
        idCard: draft.idCard.trim(),
        email: draft.email.trim(),
        position: PositionName.staff,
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
      final failure = _mapFailure(error);
      final id = error is AppFailure
          ? int.tryParse(error.fields['existingUserId'] ?? '')
          : null;
      if (id != null && id > 0) {
        try {
          final existing = await loadPersonnel('$id');
          if (existing.idCard.trim().toUpperCase() ==
              draft.idCard.trim().toUpperCase()) {
            throw PersonnelFailure(
              failure.kind,
              message: existing.isDisabled ? '请为其办理复职（已离职）' : '已有此人（仍然在岗）',
              existingPerson: existing,
            );
          }
        } on PersonnelFailure catch (lookupFailure) {
          if (lookupFailure.existingPerson != null) rethrow;
        }
      }
      throw failure;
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
            // 编辑时姓名未改写则留空：省略 realName，服务端保留存量原值，
            // 避免历史上不符合新字符集的姓名阻断无关字段的保存。
            realName: draft.name.trim().isEmpty ? null : draft.name.trim(),
            // 身份证号由表单按必填校验；邮箱仍允许用空串清除。
            idCard: draft.idCard.trim(),
            email: draft.email.trim(),
            // 生日只能从身份证推导，变更请求不提交独立 birthday。
            // 职位由组织任命派生，资料写入口不再提交 position。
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
  Future<Personnel> reinstatePersonnel(String userId) async {
    try {
      await adminContractRequest(
        _context.api,
        'POST',
        '/api/users/${_id(userId)}/restore',
      );
      _context.users.invalidate();
      return await loadPersonnel(userId);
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
      // 摘要按人员管理场景裁剪：不含身份证号、邮箱与生日 —— 三者只在详情出现，
      // 列表因此不展示，也不把缺失当成「已清除」。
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
      idCard: (detail.idCard ?? '').trim(),
      email: (detail.email ?? '').trim(),
      birthday: _dateOnly(detail.birthday),
      position: position,
      phone: (detail.phone ?? '').trim(),
      mbti: MbtiType.tryParse(detail.mbti),
      status: status,
    );
  }

  /// 生日只有日历日语义：契约以 `yyyy-MM-dd` 传输，页面也只比较年月日。
  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);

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
    final contractErrors = <EmployeeContractField, String>{};
    for (final entry in error.fields.entries) {
      if (entry.key == 'contract') {
        contractErrors[EmployeeContractField.attachment] = entry.value;
        continue;
      }
      if (!entry.key.startsWith('contract.')) continue;
      final key = entry.key.substring('contract.'.length);
      final target = key == 'uploadReceipt'
          ? EmployeeContractField.attachment
          : EmployeeContractField.values.asNameMap()[key];
      if (target != null) contractErrors[target] = entry.value;
    }
    return PersonnelFailure(
      kind,
      message: error.userMessage,
      contractFieldErrors: Map.unmodifiable(contractErrors),
      fieldErrors: field == null
          ? const <PersonnelField, String>{}
          : <PersonnelField, String>{field: error.userMessage},
    );
  }

  static String? _normalizeSalary(String raw) {
    final value = raw.trim();
    if (!RegExp(r'^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$').hasMatch(value)) {
      return null;
    }
    final parts = value.split('.');
    final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    final normalized = '${parts[0]}.$fraction';
    return normalized == '0.00' ? null : normalized;
  }

  PersonnelField? _fieldOf(String? name) {
    switch (name) {
      case 'username':
        return PersonnelField.username;
      case 'realName':
      case 'name':
        return PersonnelField.name;
      case 'idCard':
        return PersonnelField.idCard;
      case 'email':
        return PersonnelField.email;
      case 'birthday':
        return PersonnelField.birthday;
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
