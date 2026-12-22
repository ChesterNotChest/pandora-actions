import 'package:flutter/foundation.dart';

/// 劳动合同的纯前端视图模型与准入事实。
///
/// 这些类型不是 API DTO；字段与规则来自
/// `backend--employee-contract` 与 `frontend--admin-personnel` 增量。A
/// 的生成客户端就绪后，适配器只负责把契约映射到这里的领域模型，页面不接
/// Chopper 或手写 HTTP。
@immutable
class EmployeeContractAccess {
  const EmployeeContractAccess._({
    required this.canManageContracts,
    required this.isKnown,
  });

  /// 仅 `ADMIN` 提供合同入口；`FOUNDER` 与其他职位都不显示、不发请求。
  ///
  /// 这不是服务端授权结论，只用于客户端裁剪入口；服务端仍按 `ectr` 最终拒绝。
  factory EmployeeContractAccess.forOperator({required String? positionName}) {
    final normalized = positionName?.trim() ?? '';
    final bool admin = normalized == 'ADMIN' || normalized == '管理员';
    return EmployeeContractAccess._(
      canManageContracts: admin,
      isKnown: normalized.isNotEmpty,
    );
  }

  /// 便于人员页使用已有职位枚举接入；不把创始人或登录后台误判为管理员。
  factory EmployeeContractAccess.forPositionName(Object? position) {
    final String name = switch (position) {
      String value => value,
      Enum value => value.name,
      _ => position?.toString() ?? '',
    };
    return EmployeeContractAccess.forOperator(positionName: name);
  }

  final bool canManageContracts;
  final bool isKnown;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractAccess &&
          other.canManageContracts == canManageContracts &&
          other.isKnown == isKnown;

  @override
  int get hashCode => Object.hash(canManageContracts, isKnown);
}

/// 合同期限闭集。
enum EmployeeContractTermType {
  fixed('固定期限'),
  indefinite('无固定期限');

  const EmployeeContractTermType(this.label);

  final String label;

  /// 接受 A 契约的 `FIXED` / `INDEFINITE` 字面量；不猜未知值。
  static EmployeeContractTermType? tryParse(Object? raw) {
    if (raw is EmployeeContractTermType) return raw;
    if (raw == null) return null;
    return switch (raw.toString().trim().toUpperCase()) {
      'FIXED' => fixed,
      'INDEFINITE' => indefinite,
      _ => null,
    };
  }

  String get wireName => name.toUpperCase();
}

/// 合同派生业务状态。`disabledAt` 是唯一不可逆末态。
enum EmployeeContractStatus {
  pendingActivation('未生效'),
  active('生效中'),
  expired('已到期'),
  disabled('已停用');

  const EmployeeContractStatus(this.label);

  final String label;

  /// 接受 A 契约的真实状态字面量 `PENDING`；不猜未知值。
  static EmployeeContractStatus? tryParse(Object? raw) {
    if (raw is EmployeeContractStatus) return raw;
    if (raw == null) return null;
    return switch (raw.toString().trim().toUpperCase()) {
      'PENDING' => pendingActivation,
      'ACTIVE' => active,
      'EXPIRED' => expired,
      'DISABLED' => disabled,
      _ => null,
    };
  }

  String get wireName => name.toUpperCase();
}

/// 合同视图事实。附件名只来自服务端，页面不保存原始上传文件名。
@immutable
class EmployeeContract {
  const EmployeeContract({
    required this.contractId,
    required this.userId,
    required this.contractNo,
    required this.termType,
    required this.signedOn,
    required this.startsOn,
    required this.endsOn,
    required this.salary,
    required this.disabledAt,
    required this.status,
    required this.attachmentName,
    this.downloadPath,
    this.daysRemaining,
  });

  factory EmployeeContract.fromJson(Map<String, dynamic> json) {
    final int contractId = _requireInt(json['contractId'], '合同标识');
    final int userId = _requireInt(json['userId'], '员工标识');
    final String contractNo = _requireString(json['contractNo'], '合同编号');
    final term = EmployeeContractTermType.tryParse(json['termType']);
    if (term == null) {
      throw _malformed('合同 $contractNo 的期限类型缺失或无法识别。');
    }
    final status = EmployeeContractStatus.tryParse(json['status']);
    if (status == null) {
      throw _malformed('合同 $contractNo 的状态缺失或无法识别。');
    }
    return EmployeeContract(
      contractId: contractId,
      userId: userId,
      contractNo: contractNo,
      termType: term,
      signedOn: _requireDate(json['signedOn'], '签订日期'),
      startsOn: _requireDate(json['startsOn'], '开始日期'),
      endsOn: _optionalDate(json['endsOn']),
      salary: _requireString(json['salary'], '月薪'),
      disabledAt: _optionalTimestamp(json['disabledAt']),
      status: status,
      attachmentName: _requireString(json['attachmentName'], '附件名'),
      downloadPath: _optionalString(json['downloadPath']),
      daysRemaining: json['daysRemaining'] == null
          ? null
          : _requireInt(json['daysRemaining'], '剩余天数'),
    );
  }

  final int contractId;
  final int userId;
  final String contractNo;
  final EmployeeContractTermType termType;
  final DateTime signedOn;
  final DateTime startsOn;
  final DateTime? endsOn;
  final String salary;
  final DateTime? disabledAt;
  final EmployeeContractStatus status;

  /// 服务端派生并安全化后的下载名；不使用上传临时文件名。
  final String attachmentName;

  /// 服务端生成的受控下载路径；为空时客户端按 A 契约路径回退。
  final String? downloadPath;

  /// 生效中且 0–30 天内的剩余自然日；其余为 null，由服务端派生。
  final int? daysRemaining;

  bool get isDisabled =>
      disabledAt != null || status == EmployeeContractStatus.disabled;

  EmployeeContract copyWith({EmployeeContractStatus? status}) =>
      EmployeeContract(
        contractId: contractId,
        userId: userId,
        contractNo: contractNo,
        termType: termType,
        signedOn: signedOn,
        startsOn: startsOn,
        endsOn: endsOn,
        salary: salary,
        disabledAt: disabledAt,
        status: status ?? this.status,
        attachmentName: attachmentName,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContract &&
          other.contractId == contractId &&
          other.userId == userId &&
          other.contractNo == contractNo &&
          other.termType == termType &&
          other.signedOn == signedOn &&
          other.startsOn == startsOn &&
          other.endsOn == endsOn &&
          other.salary == salary &&
          other.disabledAt == disabledAt &&
          other.status == status &&
          other.attachmentName == attachmentName;

  @override
  int get hashCode => Object.hash(
    contractId,
    userId,
    contractNo,
    termType,
    signedOn,
    startsOn,
    endsOn,
    salary,
    disabledAt,
    status,
    attachmentName,
  );

  static int _requireInt(Object? value, String label) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw _malformed('$label缺失或格式不正确。');
  }

  static String _requireString(Object? value, String label) {
    final String text = value?.toString().trim() ?? '';
    if (text.isEmpty) throw _malformed('$label缺失。');
    return text;
  }

  static String? _optionalString(Object? value) {
    final String text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// DATE 契约只保留年月日；不改写时分秒语义。
  static DateTime _requireDate(Object? value, String label) {
    final DateTime? date = _optionalDate(value);
    if (date == null) throw _malformed('$label缺失或格式不正确。');
    return date;
  }

  static DateTime? _optionalDate(Object? value) {
    if (value == null) return null;
    final String text = value.toString().trim();
    if (text.isEmpty) return null;
    final DateTime? parsed =
        DateTime.tryParse(text) ??
        DateTime.tryParse('${text}T00:00:00') ??
        DateTime.tryParse(text.replaceFirst('/', '-'));
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  static DateTime? _optionalTimestamp(Object? value) {
    if (value == null) return null;
    final String text = value.toString().trim();
    if (text.isEmpty) return null;
    final DateTime? parsed = DateTime.tryParse(text);
    if (parsed == null) throw _malformed('停用时间格式不正确。');
    return parsed;
  }

  static StateError _malformed(String message) => StateError(message);
}

/// 历史列表一页及其全局默认选择。
@immutable
class EmployeeContractPage {
  const EmployeeContractPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.defaultContractId,
    required this.asOfDate,
  });

  factory EmployeeContractPage.fromJson(Map<String, dynamic> json) {
    final items = <EmployeeContract>[];
    final rawItems = json['items'];
    if (rawItems is! List) throw StateError('合同列表缺少 items。');
    for (final item in rawItems) {
      if (item is! Map<String, dynamic>) throw StateError('合同列表格式无法识别。');
      items.add(EmployeeContract.fromJson(item));
    }
    return EmployeeContractPage(
      items: List<EmployeeContract>.unmodifiable(items),
      page: _int(json['page'], '页号'),
      size: _int(json['size'], '页大小'),
      total: _int(json['total'], '总数'),
      defaultContractId: json['defaultContractId'] == null
          ? null
          : _int(json['defaultContractId'], '默认合同标识'),
      asOfDate: _optionalDate(json['asOfDate']),
    );
  }

  final List<EmployeeContract> items;
  final int page;
  final int size;
  final int total;
  final int? defaultContractId;
  final DateTime? asOfDate;

  bool get hasMore => items.isNotEmpty && (page + 1) * size < total;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractPage &&
          other.page == page &&
          other.size == size &&
          other.total == total &&
          other.defaultContractId == defaultContractId &&
          other.asOfDate == asOfDate &&
          _listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(
    page,
    size,
    total,
    defaultContractId,
    asOfDate,
    Object.hashAll(items),
  );

  static int _int(Object? value, String label) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw StateError('$label缺失或格式不正确。');
  }

  static DateTime? _optionalDate(Object? value) {
    if (value == null) return null;
    final String text = value.toString().trim();
    final DateTime? parsed = DateTime.tryParse(text);
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  static bool _listEquals(
    List<EmployeeContract> left,
    List<EmployeeContract> right,
  ) {
    if (identical(left, right)) return true;
    if (left.length != right.length) return false;
    for (int i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }
}

/// 金额全程使用十进制字符串，避免大额月薪经浮点数舍入。
String? normalizeContractSalary(String input) {
  final value = input.trim();
  if (!RegExp(r'^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$').hasMatch(value)) {
    return null;
  }
  final parts = value.split('.');
  final fraction = parts.length == 1 ? '00' : parts.last.padRight(2, '0');
  if (parts.first == '0' && fraction == '00') return null;
  return '${parts.first}.$fraction';
}

/// 识别端点返回的六字段候选；任一字段缺失或无效均为 null。
@immutable
class EmployeeContractRecognition {
  const EmployeeContractRecognition({
    this.idCard,
    this.name,
    this.phone,
    this.startsOn,
    this.endsOn,
    this.salary,
  });

  factory EmployeeContractRecognition.fromJson(Map<String, dynamic> json) {
    String? field(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String) throw const FormatException('识别字段格式错误');
      return value;
    }

    DateTime? date(String key) {
      final value = field(key);
      if (value == null) return null;
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
        final parts = value.split('-').map(int.parse).toList();
        final result = DateTime(parts[0], parts[1], parts[2]);
        if (result.year == parts[0] &&
            result.month == parts[1] &&
            result.day == parts[2]) {
          return result;
        }
      }
      throw const FormatException('识别日期格式错误');
    }

    final salary = field('salary');
    if (salary != null && normalizeContractSalary(salary) != salary) {
      throw const FormatException('识别月薪格式错误');
    }
    return EmployeeContractRecognition(
      idCard: field('idCard'),
      name: field('name'),
      phone: field('phone'),
      startsOn: date('startsOn'),
      endsOn: date('endsOn'),
      salary: salary,
    );
  }

  final String? idCard, name, phone, salary;
  final DateTime? startsOn, endsOn;

  bool get hasRecognizableFields =>
      idCard != null ||
      name != null ||
      phone != null ||
      startsOn != null ||
      endsOn != null ||
      salary != null;
}

enum EmployeeContractIdentityField {
  idCard('身份证号'),
  name('姓名'),
  phone('手机号');

  const EmployeeContractIdentityField(this.label);
  final String label;
}

@immutable
class EmployeeContractIdentityMismatch {
  const EmployeeContractIdentityMismatch(
    this.field,
    this.recognizedValue,
    this.employeeValue,
  );

  final EmployeeContractIdentityField field;
  final String recognizedValue;
  final String employeeValue;
}

List<EmployeeContractIdentityMismatch> identityMismatches(
  EmployeeContractRecognition recognition, {
  required String idCard,
  required String name,
  required String phone,
}) {
  final result = <EmployeeContractIdentityMismatch>[];
  void compare(
    EmployeeContractIdentityField field,
    String? value,
    String employee,
  ) {
    final recognized = value?.trim() ?? '';
    if (recognized.isEmpty) return;
    final current = employee.trim();
    final matches = field == EmployeeContractIdentityField.idCard
        ? recognized.toUpperCase() == current.toUpperCase()
        : recognized == current;
    if (!matches) {
      result.add(EmployeeContractIdentityMismatch(field, recognized, current));
    }
  }

  compare(EmployeeContractIdentityField.idCard, recognition.idCard, idCard);
  compare(EmployeeContractIdentityField.name, recognition.name, name);
  compare(EmployeeContractIdentityField.phone, recognition.phone, phone);
  return result;
}

/// 未提交新合同的输入；`receipt` 只在本次附件上传成功后出现。
@immutable
class EmployeeContractDraft {
  const EmployeeContractDraft({
    required this.contractNo,
    required this.termType,
    required this.signedOn,
    required this.startsOn,
    required this.endsOn,
    this.salary = '',
    this.uploadReceipt,
  });

  factory EmployeeContractDraft.empty() => EmployeeContractDraft(
    contractNo: '',
    termType: null,
    signedOn: null,
    startsOn: null,
    endsOn: null,
  );

  final String contractNo;
  final EmployeeContractTermType? termType;
  final DateTime? signedOn;
  final DateTime? startsOn;
  final DateTime? endsOn;
  final String salary;
  final String? uploadReceipt;

  bool get isBlank =>
      contractNo.trim().isEmpty &&
      termType == null &&
      signedOn == null &&
      startsOn == null &&
      endsOn == null &&
      salary.isEmpty;

  EmployeeContractDraft copyWith({
    String? contractNo,
    EmployeeContractTermType? termType,
    DateTime? signedOn,
    DateTime? startsOn,
    DateTime? endsOn,
    String? salary,
    bool clearReceipt = false,
    String? uploadReceipt,
  }) => EmployeeContractDraft(
    contractNo: contractNo ?? this.contractNo,
    termType: termType ?? this.termType,
    signedOn: signedOn ?? this.signedOn,
    startsOn: startsOn ?? this.startsOn,
    endsOn: endsOn ?? this.endsOn,
    salary: salary ?? this.salary,
    uploadReceipt: clearReceipt ? null : uploadReceipt ?? this.uploadReceipt,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractDraft &&
          other.contractNo == contractNo &&
          other.termType == termType &&
          other.signedOn == signedOn &&
          other.startsOn == startsOn &&
          other.endsOn == endsOn &&
          other.salary == salary &&
          other.uploadReceipt == uploadReceipt;

  @override
  int get hashCode => Object.hash(
    contractNo,
    termType,
    signedOn,
    startsOn,
    endsOn,
    salary,
    uploadReceipt,
  );
}

/// 附件字段错误目标。
enum EmployeeContractField {
  contractNo('合同编号'),
  termType('期限类型'),
  signedOn('签订日期'),
  startsOn('开始日期'),
  endsOn('结束日期'),
  salary('月薪'),
  attachment('附件');

  const EmployeeContractField(this.label);

  final String label;
}

/// 服务端停用结果：A 只返回 contractId 与 disabledAt；完整事实按同 id 重读。
@immutable
class EmployeeContractDisableResult {
  const EmployeeContractDisableResult({
    required this.contractId,
    required this.disabledAt,
  });

  factory EmployeeContractDisableResult.fromJson(Map<String, dynamic> json) {
    return EmployeeContractDisableResult(
      contractId: EmployeeContract._requireInt(json['contractId'], '合同标识'),
      disabledAt:
          EmployeeContract._optionalTimestamp(json['disabledAt']) ??
          (throw StateError('停用结果缺少停用时间。')),
    );
  }

  final int contractId;
  final DateTime disabledAt;
}

/// 服务端上传凭据；页面只保留 receipt 与展示事实。
@immutable
class EmployeeContractUploadReceipt {
  const EmployeeContractUploadReceipt({
    required this.receipt,
    required this.fileName,
    required this.size,
    required this.expiresAt,
  });

  factory EmployeeContractUploadReceipt.fromJson(Map<String, dynamic> json) {
    return EmployeeContractUploadReceipt(
      receipt: _requireString(json['uploadReceipt'] ?? json['receipt'], '上传凭据'),
      fileName: _requireString(json['fileName'] ?? json['displayName'], '文件名'),
      size: _int(json['size'], '文件大小'),
      expiresAt: _requireTimestamp(json['expiresAt'], '凭据有效期'),
    );
  }

  final String receipt;
  final String fileName;
  final int size;
  final DateTime expiresAt;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractUploadReceipt &&
          other.receipt == receipt &&
          other.fileName == fileName &&
          other.size == size &&
          other.expiresAt == expiresAt;

  @override
  int get hashCode => Object.hash(receipt, fileName, size, expiresAt);

  static String _requireString(Object? value, String label) {
    final String text = value?.toString().trim() ?? '';
    if (text.isEmpty) throw StateError('$label缺失。');
    return text;
  }

  static int _int(Object? value, String label) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw StateError('$label缺失或格式不正确。');
  }

  static DateTime _requireTimestamp(Object? value, String label) {
    final DateTime? parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) throw StateError('$label缺失或格式不正确。');
    return parsed;
  }
}

/// 服务端受控下载结果；调用方不得缓存或拼接公开 OSS 地址。
@immutable
class EmployeeContractAttachment {
  const EmployeeContractAttachment({
    required this.contractId,
    required this.fileName,
    required this.bytes,
  });

  final int contractId;
  final String fileName;
  final List<int> bytes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractAttachment &&
          other.contractId == contractId &&
          other.fileName == fileName &&
          _listEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hash(contractId, fileName, Object.hashAll(bytes));

  static bool _listEquals(List<int> left, List<int> right) {
    if (identical(left, right)) return true;
    if (left.length != right.length) return false;
    for (int i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }
}

enum EmployeeContractReminderKind {
  expiring,
  expired,
  noContract,
  noValidContract,
}

/// 员工行合同提醒事实；分类和天数由服务端派生。
@immutable
class EmployeeContractReminder {
  const EmployeeContractReminder({
    required this.userId,
    required this.contractId,
    required this.daysRemaining,
    this.kind = EmployeeContractReminderKind.expiring,
  });

  factory EmployeeContractReminder.fromJson(Map<String, dynamic> json) {
    final kind = switch (json['kind']) {
      'EXPIRING' => EmployeeContractReminderKind.expiring,
      'EXPIRED' => EmployeeContractReminderKind.expired,
      'NO_CONTRACT' => EmployeeContractReminderKind.noContract,
      'NO_VALID_CONTRACT' => EmployeeContractReminderKind.noValidContract,
      _ => throw StateError('合同提醒分类缺失或不正确。'),
    };
    final contractId = json['contractId'] == null
        ? null
        : _int(json['contractId'], '合同标识');
    final days = json['daysRemaining'] == null
        ? null
        : _int(json['daysRemaining'], '剩余天数');
    if (kind == EmployeeContractReminderKind.expiring &&
        (contractId == null || days == null || days < 0 || days > 30)) {
      throw StateError('到期提醒缺少合法合同或天数。');
    }
    if (kind == EmployeeContractReminderKind.expired && contractId == null) {
      throw StateError('已到期提醒缺少合同标识。');
    }
    if (kind != EmployeeContractReminderKind.expiring && days != null) {
      throw StateError('非即将到期提醒不得包含剩余天数。');
    }
    return EmployeeContractReminder(
      userId: _int(json['userId'], '员工标识'),
      contractId: contractId,
      daysRemaining: days,
      kind: kind,
    );
  }

  final int userId;
  final int? contractId;
  final int? daysRemaining;
  final EmployeeContractReminderKind kind;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractReminder &&
          other.userId == userId &&
          other.contractId == contractId &&
          other.daysRemaining == daysRemaining &&
          other.kind == kind;

  @override
  int get hashCode => Object.hash(userId, contractId, daysRemaining, kind);

  static int _int(Object? value, String label) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
    throw StateError('$label缺失或格式不正确。');
  }
}

@immutable
class EmployeeContractReminderPage {
  const EmployeeContractReminderPage({
    required this.asOfDate,
    required this.items,
  });

  factory EmployeeContractReminderPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) throw StateError('提醒结果缺少 items。');
    return EmployeeContractReminderPage(
      asOfDate: _optionalDate(json['asOfDate']),
      items: List<EmployeeContractReminder>.unmodifiable(
        <EmployeeContractReminder>[
          for (final item in rawItems)
            if (item is Map<String, dynamic>)
              EmployeeContractReminder.fromJson(item),
        ],
      ),
    );
  }

  final DateTime? asOfDate;
  final List<EmployeeContractReminder> items;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractReminderPage &&
          other.asOfDate == asOfDate &&
          _listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(asOfDate, Object.hashAll(items));

  static DateTime? _optionalDate(Object? value) {
    if (value == null) return null;
    final DateTime? parsed = DateTime.tryParse(value.toString());
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  static bool _listEquals(
    List<EmployeeContractReminder> left,
    List<EmployeeContractReminder> right,
  ) {
    if (identical(left, right)) return true;
    if (left.length != right.length) return false;
    for (int i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }
}

/// 共享的不可变集合比较，避免模型文件间私有重复。
bool employeeContractListEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) return true;
  if (left.length != right.length) return false;
  for (int i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

/// 合同草稿/PDF/月薪的共享纯校验，供已有员工合同与首份合同表单复用。
abstract final class EmployeeContractRules {
  static const int maxContractNoCodePoints = 64;
  static const int maxAttachmentBytes = 20 * 1024 * 1024;

  static String? normalizeSalary(String input) =>
      normalizeContractSalary(input);

  static Map<EmployeeContractField, String> validateDraft(
    EmployeeContractDraft draft,
  ) {
    final errors = <EmployeeContractField, String>{};
    final salaryError = normalizeSalary(draft.salary) == null
        ? '月薪必须大于 0，最多 16 位整数和 2 位小数。'
        : null;
    if (salaryError != null) errors[EmployeeContractField.salary] = salaryError;
    final contractNo = draft.contractNo.trim();
    if (contractNo.isEmpty) {
      errors[EmployeeContractField.contractNo] = '请填写合同编号。';
    } else if (contractNo.runes.length > maxContractNoCodePoints) {
      errors[EmployeeContractField.contractNo] =
          '合同编号不能超过 $maxContractNoCodePoints 码点。';
    }
    if (draft.termType == null) {
      errors[EmployeeContractField.termType] = '请选择期限类型。';
    }
    if (draft.signedOn == null) {
      errors[EmployeeContractField.signedOn] = '请选择签订日期。';
    }
    if (draft.startsOn == null) {
      errors[EmployeeContractField.startsOn] = '请选择开始日期。';
    }
    if (draft.termType == EmployeeContractTermType.fixed) {
      if (draft.endsOn == null) {
        errors[EmployeeContractField.endsOn] = '固定期限请选择结束日期。';
      } else if (draft.startsOn != null &&
          _dateOnly(draft.endsOn!).isBefore(_dateOnly(draft.startsOn!))) {
        errors[EmployeeContractField.endsOn] = '结束日期不能早于开始日期。';
      }
    } else if (draft.termType == EmployeeContractTermType.indefinite &&
        draft.endsOn != null) {
      errors[EmployeeContractField.endsOn] = '无固定期限不填写结束日期。';
    }
    return errors;
  }

  static String? validateFile({
    required String fileName,
    required List<int> bytes,
  }) {
    final name = fileName.trim().toLowerCase();
    if (!name.endsWith('.pdf')) return '只支持 PDF 文件。';
    if (bytes.isEmpty) return '请选择非空 PDF 文件。';
    if (bytes.length > maxAttachmentBytes) return 'PDF 不能超过 20 MiB。';
    final bool pdfHeader =
        bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2d;
    if (!pdfHeader) return '文件不是有效的 PDF。';
    return null;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
