import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

// 「我的」页（frontend--field-profile）的应用层视图模型与失败类型。
//
// 这些类型**不是 API DTO**：不序列化、不映射 HTTP 字段、不猜端点。
// 真实适配器要等 `standard--backend-api-contract` 派生的共用客户端就绪后，
// 由页面之外的一层把契约响应映射成这里的读数；在那之前生产环境只有
// `UnavailableProfileRepository` 一条路径 —— 它显式失败，不返回假数据。

/// 东八区（UTC+08:00）业务时区下的自然月。
///
/// 统计窗口是当前自然月，从 1 日到当月最后一日；不用滚动 30/365 天窗口。
@immutable
class ProfileMonth implements Comparable<ProfileMonth> {
  const ProfileMonth(this.year, this.month);

  final int year;

  /// 1..12。
  final int month;

  factory ProfileMonth.of(DateTime date) => ProfileMonth(date.year, date.month);

  /// 当月天数（按真实日历，含闰年 2 月）。
  int get daysInMonth => DateTime.utc(year, month + 1, 0).day;

  /// 当月 1 日（业务日历日，只用于网格与比较，不用它取「今天」）。
  DateTime get firstDay => DateTime.utc(year, month, 1);

  /// 当月末日（业务日历日）。
  DateTime get lastDay => DateTime.utc(year, month, daysInMonth);

  /// 指定日是否落在本月（1..当月天数）。越界数据一律不算本月。
  bool containsDay(int day) => day >= 1 && day <= daysInMonth;

  /// 与 `AppDate.month` 相同的 `YYYY.MM` 写法。
  String get label =>
      '${year.toString().padLeft(4, '0')}.${month.toString().padLeft(2, '0')}';

  /// 查询指纹：同一个自然月必须得到同一个 key，供加载合并与跨月切换判断。
  String get queryKey =>
      'profile-stats:$year-${month.toString().padLeft(2, '0')}';

  @override
  int compareTo(ProfileMonth other) => year != other.year
      ? year.compareTo(other.year)
      : month.compareTo(other.month);

  @override
  bool operator ==(Object other) =>
      other is ProfileMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => label;
}

/// 业务时钟：统计窗口按服务端约定的东八区自然日/自然月计算。
///
/// 不读本机时区（本机时区未必是 UTC+8），也不使用滚动窗口。
/// `fixedNow` / `nowProvider` 只供测试与联调注入，不改变生产语义。
@immutable
class ProfileClock {
  const ProfileClock({
    this.offset = BusinessTime.defaultOffset,
    this.fixedNow,
    this.nowProvider,
  });

  /// 从构建配置构造（默认 `+08:00`）。
  factory ProfileClock.fromEnvironment({BusinessTime? time}) {
    return ProfileClock(
      offset: (time ?? BusinessTime.fromEnvironment()).offset,
    );
  }

  /// 向后兼容的默认业务偏移。
  static const Duration businessOffset = BusinessTime.defaultOffset;

  /// 业务时区相对 UTC 的偏移；服务端配置若调整，只改注入值。
  final Duration offset;

  /// 固定时刻（测试用）。读到时先转 UTC 再加偏移。
  final DateTime? fixedNow;

  /// 动态时刻来源（测试用：验证跨日/跨月切换）。
  final DateTime Function()? nowProvider;

  /// 业务时区编解码。
  BusinessTime get time => BusinessTime(offset);

  /// 业务墙钟时刻（UTC 标记、组件为业务时区墙钟）。
  DateTime now() {
    final DateTime source = nowProvider?.call() ?? fixedNow ?? DateTime.now();
    return time.toWall(source);
  }

  /// 把一个 UTC 瞬时换算成业务日历日（UTC 标记、只含年月日）。
  DateTime businessDateOf(DateTime instant) => time.dateOfInstant(instant);

  /// 当前业务自然月。
  ProfileMonth currentMonth() => ProfileMonth.of(now());
}

/// 本人资料读数。
///
/// 字段闭集来自 `backend--user`：用户 id、姓名、身份证号、邮箱、生日、职位名、
/// 电话号码、MBTI。本轮**没有**职称字段：模型不设、页面不显示。年龄已删除：
/// 它是生日的派生值，两者同存必然漂移。
@immutable
class ProfileUser {
  const ProfileUser({
    required this.id,
    required this.name,
    this.idCard,
    this.email,
    this.birthday,
    this.positionName,
    this.phone,
    this.mbti,
  });

  /// 用户 id。仅用于内部身份与头像读取，不在资料页展示。
  final String id;

  /// 姓名 —— 身份字段：契约的本人改资料形状不提供它，本人只读。
  final String name;

  /// 身份证号 —— 身份字段：同样只接受管理员改写，本人只读。
  final String? idCard;

  /// 邮箱；未登记时为空。
  final String? email;

  /// 生日；未登记时为 `null`。
  final DateTime? birthday;

  /// 职位名。只读（Q-94 临时边界：本人改职位会改动权限来源，本页不提供该入口）。
  final String? positionName;

  final String? phone;

  final String? mbti;

  /// 头像标识。
  ///
  /// `backend--user` 没有头像列，也不允许引入外部素材，因此用姓名首个字素做
  /// 确定性标识 —— 这是对真实姓名的呈现，不是伪造的头像图片。
  String get avatarInitial {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first);
  }

  bool get hasPosition =>
      positionName != null && positionName!.trim().isNotEmpty;

  /// 职位缺失时如实说明，不猜一个职位。
  String get positionLabel => hasPosition ? positionName!.trim() : '职位未记录';

  /// 进入编辑时的草稿基线（只含本人可写字段）。
  ProfileDraft toDraft() => ProfileDraft(
    email: email ?? '',
    birthday: birthday,
    phone: phone ?? '',
    mbti: mbti ?? '',
  );
}

/// 本人资料表单字段（用于把错误文字定位到字段）。
///
/// 只包含本人可写字段：姓名与身份证号是身份字段，契约的本人改资料形状里
/// 没有它们，本页因此不提供编辑控件，也不进字段错误集合。
enum ProfileField { email, birthday, phone, mbti }

/// 本人可写字段的表单草稿。
///
/// 只含本人可改的四个字段；姓名、身份证号与职位名留在只读区，用户 id 不展示。
/// 生日用 `DateTime?` 表达未填写：生日没有「清除」语义（服务端把 `null`
/// 视为保留原值），因此草稿的空值只出现在从未登记的情形。
@immutable
class ProfileDraft {
  const ProfileDraft({
    this.email = '',
    this.birthday,
    this.phone = '',
    this.mbti = '',
  });

  final String email;

  /// 生日；`null` 表示未登记 / 保留原值。
  final DateTime? birthday;

  final String phone;

  /// MBTI 原文；大写化的读法见 [normalizedMbti]。
  final String mbti;

  /// MBTI 的规范读法；留空为 `null`。更新适配器必须把留空转换为空文本提交，
  /// 因为后端把 `null` 视为「不修改」，空文本才表示清除。
  String? get normalizedMbti {
    final String value = mbti.trim().toUpperCase();
    return value.isEmpty ? null : value;
  }

  bool get isEmpty =>
      email.trim().isEmpty &&
      birthday == null &&
      phone.trim().isEmpty &&
      mbti.trim().isEmpty;

  ProfileDraft copyWith({
    String? email,
    DateTime? birthday,
    String? phone,
    String? mbti,
  }) => ProfileDraft(
    email: email ?? this.email,
    // 生日没有清除语义：null 表示保留当前输入。
    birthday: birthday ?? this.birthday,
    phone: phone ?? this.phone,
    mbti: mbti ?? this.mbti,
  );

  /// 电话上限，按去除首尾空白后的 Unicode 代码点计（Q-97）。
  static const int phoneMaxCodePoints = 32;

  /// 邮箱长度上限，与服务端列宽一致。
  static const int maxEmailLength = 128;

  /// 生日的合理下界：早于它一律视为录入错误。
  static final DateTime minBirthday = DateTime(1900, 1, 1);

  /// 与后端 `Character.isISOControl` 对齐：C0、DEL 与 C1 控制字符。
  static final RegExp _isoControls = RegExp(r'[\x00-\x1F\x7F-\x9F]');

  /// 邮箱形状：与服务端同一条正则 —— 单个 `@`，域名含点号，顶级域至少两位字母。
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  /// 前端结构性校验：与服务端同口径的字段边界。
  ///
  /// 邮箱与生日都可留空；邮箱非空时须符合地址形状，生日非空时不得晚于
  /// [today]（供测试注入），也不得早于 1900-01-01。
  Map<ProfileField, String> validate({DateTime? today}) {
    final Map<ProfileField, String> errors = <ProfileField, String>{};

    final String emailValue = email.trim();
    if (emailValue.isNotEmpty &&
        (emailValue.length > maxEmailLength ||
            !_emailPattern.hasMatch(emailValue))) {
      errors[ProfileField.email] = '邮箱请填写如 name@example.com 的地址';
    }

    final DateTime? birthdayValue = birthday;
    if (birthdayValue != null) {
      final DateTime date = DateTime(
        birthdayValue.year,
        birthdayValue.month,
        birthdayValue.day,
      );
      // 「今天」按业务时区取：设备本地日不等于业务日，跨日窗口会误拒业务当天。
      final DateTime now = today ?? BusinessTime.fromEnvironment().today();
      final DateTime limit = DateTime(now.year, now.month, now.day);
      if (date.isAfter(limit)) {
        errors[ProfileField.birthday] = '生日不能晚于今天';
      } else if (date.isBefore(minBirthday)) {
        errors[ProfileField.birthday] = '生日不能早于 1900-01-01';
      }
    }

    final String phoneValue = phone.trim();
    if (phoneValue.runes.length > phoneMaxCodePoints) {
      errors[ProfileField.phone] = '电话号码最多 $phoneMaxCodePoints 个字符';
    } else if (_isoControls.hasMatch(phoneValue)) {
      errors[ProfileField.phone] = '电话号码不能包含控制字符';
    }

    final String mbtiValue = mbti.trim();
    if (mbtiValue.isNotEmpty && !ProfileMbti.isKnownType(mbtiValue)) {
      errors[ProfileField.mbti] = 'MBTI 请填写 16 型之一，如 INTJ';
    }

    return errors;
  }

  bool get isValid => validate().isEmpty;

  /// 值相等：用于「草稿是否真的变了」的判断。
  ///
  /// 文本输入框的 controller 在**光标/选择变化**时也会通知监听者，
  /// 那不是编辑；按值判等才能避免把提交结果（失败提示、字段错误）误清掉。
  @override
  bool operator ==(Object other) =>
      other is ProfileDraft &&
      other.email == email &&
      other.birthday == birthday &&
      other.phone == phone &&
      other.mbti == mbti;

  @override
  int get hashCode => Object.hash(email, birthday, phone, mbti);

  @override
  String toString() =>
      'ProfileDraft(email: $email, birthday: $birthday, '
      'phone: $phone, mbti: $mbti)';
}

/// MBTI 的已确认取值集合（16 型），大小写不敏感。
///
/// 只接受真实的 16 型组合（如 `INTJ`），不使用「任意 4 个维度字母」的宽松规则 ——
/// 那会误收 `IIII` 这类不存在的类型。Q-97 已确认字段可空，非空时必须是 16 型之一。
class ProfileMbti {
  const ProfileMbti._();

  /// 16 型全量（四个维度各取一个字母的全部合法组合）。
  static const Set<String> types = <String>{
    'ISTJ',
    'ISFJ',
    'INFJ',
    'INTJ',
    'ISTP',
    'ISFP',
    'INFP',
    'INTP',
    'ESTP',
    'ESFP',
    'ENFP',
    'ENTP',
    'ESTJ',
    'ESFJ',
    'ENFJ',
    'ENTJ',
  };

  /// 是否 16 型之一（忽略大小写与首尾空白）。
  static bool isKnownType(String value) =>
      types.contains(value.trim().toUpperCase());
}

/// 本人改密表单字段。
enum ProfilePasswordField { currentPassword, newPassword, confirmPassword }

/// 本人改密草稿。
///
/// 只针对当前登录账号：**没有**账号/用户名选择字段，也不能指定他人（backend--user
/// 「更改他人密码」拒绝该请求）。密码内容只存在于本对象与提交动作里，不进入控制器字段。
@immutable
class ProfilePasswordDraft {
  const ProfilePasswordDraft({
    this.currentPassword = '',
    this.newPassword = '',
    this.confirmPassword = '',
  });

  final String currentPassword;
  final String newPassword;
  final String confirmPassword;

  /// 新密码下限，沿用后端 `PasswordPolicy` 的 `String.length` 口径
  /// （UTF-16 代码单元），不按 Unicode 代码点另行改算。
  static const int minLength = 8;

  /// 新密码上限，按 UTF-8 字节计（Q-97，与 BCrypt 输入上限一致）。
  static const int maxUtf8Bytes = 72;

  /// 前端结构性校验；当前密码核验由服务端负责（backend--user）。
  ///
  /// Q-97 已确认：当前密码非空；新密码非空、至少 8 个字符（沿用后端
  /// `String.length` 的 UTF-16 代码单元口径）、UTF-8 不超过 72 字节；两次
  /// 新密码一致。不追加复杂度或「不得与当前相同」等未确认限制。
  Map<ProfilePasswordField, String> validate() {
    final Map<ProfilePasswordField, String> errors =
        <ProfilePasswordField, String>{};

    if (currentPassword.isEmpty) {
      errors[ProfilePasswordField.currentPassword] = '请输入当前密码';
    }

    if (newPassword.trim().isEmpty) {
      errors[ProfilePasswordField.newPassword] = '请输入新密码';
    } else if (newPassword.length < minLength) {
      errors[ProfilePasswordField.newPassword] = '新密码至少 $minLength 个字符';
    } else if (utf8.encode(newPassword).length > maxUtf8Bytes) {
      errors[ProfilePasswordField.newPassword] = '新密码不能超过 $maxUtf8Bytes 字节';
    }

    if (confirmPassword.isEmpty) {
      errors[ProfilePasswordField.confirmPassword] = '请再次输入新密码';
    } else if (confirmPassword != newPassword) {
      errors[ProfilePasswordField.confirmPassword] = '两次输入的新密码不一致';
    }

    return errors;
  }

  bool get isValid => validate().isEmpty;

  /// 绝不回显密码内容。
  @override
  String toString() => 'ProfilePasswordDraft(***)';
}

/// 当月活跃度与工作量读数。
@immutable
class ProfileMonthlyStats {
  const ProfileMonthlyStats._({
    required this.month,
    required this.savedDays,
    required this.referencedTaskIds,
    required this.workloadAvailable,
  });

  /// 规范化入口：按东八区自然月收敛数据。
  ///
  /// 越界日期（0、32…）与空任务 id 一律丢弃：它们不进入热图，也不计入工作量。
  /// 任务引用在这里去重 —— 同一任务被多天或多篇日志引用只计一次。
  factory ProfileMonthlyStats.of({
    required ProfileMonth month,
    Iterable<int> savedDays = const <int>[],
    Iterable<String> referencedTaskIds = const <String>[],
    bool workloadAvailable = true,
  }) {
    final Set<int> days = <int>{};
    for (final int day in savedDays) {
      if (month.containsDay(day)) days.add(day);
    }

    final Set<String> tasks = <String>{};
    for (final String taskId in referencedTaskIds) {
      final String trimmed = taskId.trim();
      if (trimmed.isNotEmpty) tasks.add(trimmed);
    }

    return ProfileMonthlyStats._(
      month: month,
      savedDays: Set<int>.unmodifiable(days),
      referencedTaskIds: Set<String>.unmodifiable(tasks),
      workloadAvailable: workloadAvailable,
    );
  }

  final ProfileMonth month;

  /// 有日志记为 1 的日期（当月内）；不在集合里即 0。
  final Set<int> savedDays;

  /// 当月日志实际引用过的**不同**任务 id（已去重）。
  final Set<String> referencedTaskIds;

  /// 显式标记本次统计是否成功从日志原文恢复引用数据。
  ///
  /// 正常路径由 [JournalContentCodec] 从原文尾部还原；若未来读取不到可
  /// 识别的原文，页面必须说明工作量暂不可得，不能把缺失映射成 0。
  final bool workloadAvailable;

  bool hasLogOn(int day) => savedDays.contains(day);

  /// 活跃度：本月保存过日志的天数（同一天多次编辑只计一次）。
  int get activeDayCount => savedDays.length;

  /// 工作量：本月日志引用的不同任务数量（同一任务多天引用只计一次）。
  ///
  /// [workloadAvailable] 为 false 时该值没有业务含义，页面不得直接显示它。
  int get workloadTaskCount => referencedTaskIds.length;

  /// 真实零值（无日志、无任务引用）——页面如实显示 0，不当作失败或空态。
  bool get isZero => savedDays.isEmpty && referencedTaskIds.isEmpty;

  @override
  String toString() =>
      'ProfileMonthlyStats(${month.label}, '
      'savedDays: $activeDayCount, workload: $workloadTaskCount)';
}

/// 稳定失败族（对齐 `backend--user`「用户业务失败映射到稳定错误码」）。
enum ProfileFailureKind {
  unauthenticated,
  forbidden,
  notFound,
  validation,
  conflict,
  rateLimited,
  network,
  server,
  unknown,
}

extension ProfileFailureKindCode on ProfileFailureKind {
  /// 后端稳定 code；本地网络失败与未知失败没有对应 code，返回 `null`（不编造）。
  String? get backendCode => switch (this) {
    ProfileFailureKind.unauthenticated => 'UNAUTHENTICATED',
    ProfileFailureKind.forbidden => 'FORBIDDEN',
    ProfileFailureKind.notFound => 'NOT_FOUND',
    ProfileFailureKind.validation => 'VALIDATION_FAILED',
    ProfileFailureKind.conflict => 'STATE_CONFLICT',
    ProfileFailureKind.rateLimited => 'RATE_LIMITED',
    ProfileFailureKind.server => 'INTERNAL_ERROR',
    ProfileFailureKind.network => null,
    ProfileFailureKind.unknown => null,
  };
}

/// 数据源当前不可用时的**显式失败**（含尚未接入业务数据端口的情形）。
///
/// 生产默认实现只走这一条路径：不返回空结果、不返回本地假数据、
/// 不把「读不到」显示成「没有数据」。
///
/// 面向用户只暴露 [userMessage]（普通可理解的「暂不可用，请稍后重试」）；
/// [detail] 与 [operation] 供诊断（日志、联调排查）使用，**不进入界面文案**。
class BackendUnavailable implements Exception {
  const BackendUnavailable(this.operation, {this.detail});

  /// 被请求的动作（如「读取本人资料」）；用于拼装用户可读文案与诊断。
  final String operation;

  /// 诊断信息（端点是否就绪、契约状态等）：**只用于诊断，不回显给用户**。
  final String? detail;

  /// 用户可见说明：普通、无实现细节、无契约/异常信息。
  String get userMessage => '$operation暂不可用，请稍后重试';

  @override
  String toString() =>
      'BackendUnavailable($operation${detail == null ? '' : ': $detail'})';
}

/// 已连接适配器报告的业务失败。
class ProfileFailure implements Exception {
  const ProfileFailure(
    this.kind, {
    this.message,
    this.fieldErrors = const <String, String>{},
  });

  final ProfileFailureKind kind;

  /// 服务端给出的可呈现文字（可选）。为空时页面按 [kind] 给通用文字。
  final String? message;

  /// 字段级错误：键为**应用层字段名**（`name` / `currentPassword`…）。
  /// 后端字段名到应用层字段名的翻译由未来适配器负责，页面不猜后端字段名。
  final Map<String, String> fieldErrors;

  @override
  String toString() => 'ProfileFailure(${kind.name})';
}

/// 把端口返回的字段级错误映射到本人资料表单字段；无法识别的键不呈现。
Map<ProfileField, String> profileFieldErrors(Map<String, String> raw) {
  final Map<ProfileField, String> mapped = <ProfileField, String>{};
  for (final ProfileField field in ProfileField.values) {
    final String? message = raw[field.name];
    if (message != null && message.trim().isNotEmpty) {
      mapped[field] = message.trim();
    }
  }
  return mapped;
}

/// 把端口返回的字段级错误映射到改密表单字段；无法识别的键不呈现。
Map<ProfilePasswordField, String> passwordFieldErrors(Map<String, String> raw) {
  final Map<ProfilePasswordField, String> mapped =
      <ProfilePasswordField, String>{};
  for (final ProfilePasswordField field in ProfilePasswordField.values) {
    final String? message = raw[field.name];
    if (message != null && message.trim().isNotEmpty) {
      mapped[field] = message.trim();
    }
  }
  return mapped;
}

/// 失败 → **用户可见**文字。
///
/// 面向用户只说「哪一步暂不可用 / 请稍后重试」或按失败族给普通说明：
/// 不出现契约、端点数、异常类名、堆栈、凭据或任何诊断 detail；
/// 也不把「读不到」说成「没有数据」（空与失败由页面状态区分）。
String describeProfileError(Object error) {
  if (error is BackendUnavailable) {
    // 诊断 detail 只进日志，不进界面。
    return error.userMessage;
  }

  if (error is ProfileFailure) {
    final String? message = error.message;
    if (message != null && message.trim().isNotEmpty) return message.trim();
    return switch (error.kind) {
      ProfileFailureKind.unauthenticated => '当前登录状态已失效，请重新登录',
      ProfileFailureKind.forbidden => '没有访问权限',
      ProfileFailureKind.notFound => '目标记录不存在',
      ProfileFailureKind.validation => '填写内容不符合要求，请检查后重试',
      ProfileFailureKind.conflict => '当前状态不允许该操作，请刷新后重试',
      ProfileFailureKind.rateLimited => '操作过于频繁，请稍后重试',
      ProfileFailureKind.network => '网络不可用，请检查网络后重试',
      ProfileFailureKind.server => '暂时无法完成，请稍后重试',
      ProfileFailureKind.unknown => '操作失败，请重试',
    };
  }

  return '操作失败，请重试';
}
