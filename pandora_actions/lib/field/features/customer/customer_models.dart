import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

/// A present projection may itself contain empty or nullable values.
final class CustomerProjection<T> {
  const CustomerProjection(this.value);

  final T value;
}

final class CustomerPage<T> {
  const CustomerPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
  });

  final List<T> items;
  final int page;
  final int size;
  final int total;

  bool get hasMore => (page + 1) * size < total;
}

final class CustomerDirectorySection {
  const CustomerDirectorySection({
    required this.key,
    required this.count,
    required this.firstOffset,
  });

  /// A-Z or #.
  final String key;
  final int count;
  final int firstOffset;
}

final class CustomerDirectoryPage {
  const CustomerDirectoryPage({required this.sections, required this.result});

  final List<CustomerDirectorySection> sections;
  final CustomerPage<CustomerView> result;
}

enum CustomerType { enterprise, ordinary }

typedef CustomerContact = ({String? contactName, String? contactPhone});

enum CustomerLiaisonStatus {
  pending('PENDING', '待审核'),
  approved('APPROVED', '已通过'),
  rejected('REJECTED', '已驳回');

  const CustomerLiaisonStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static CustomerLiaisonStatus? tryParse(String? value) => CustomerLiaisonStatus
      .values
      .where((status) => status.apiValue == value)
      .firstOrNull;
}

/// 客户对接记录：服务端返回完整正文与作者投影，折叠只是本地展示状态。
typedef CustomerLiaison = ({
  int id,
  int customerId,
  int authorUserId,
  String authorName,
  DateTime liaisonAt,
  String content,
  CustomerLiaisonStatus status,
  int? reviewerUserId,
  DateTime? reviewedAt,
  String? reviewComment,
});

/// 带可选可见位置的单条读取结果；旧服务未返回位置时两个位置字段为空。
final class CustomerLiaisonLocation {
  const CustomerLiaisonLocation({
    required this.liaison,
    this.positionPage,
    this.positionIndex,
  });

  final CustomerLiaison liaison;
  final int? positionPage;
  final int? positionIndex;

  bool get hasPosition => positionPage != null && positionIndex != null;
}

final class CustomerView {
  const CustomerView({
    required this.id,
    required this.name,
    required this.type,
    this.contact,
    this.address,
    this.notes,
    this.membershipExpiresOn,
    this.benefitsReturnedAmount,
    this.activityParticipationCount,
    this.noWinCount,
  });

  final int id;
  final String name;
  final CustomerType type;
  final CustomerProjection<CustomerContact?>? contact;
  final CustomerProjection<String?>? address;
  final CustomerProjection<String?>? notes;

  /// 会员到期日与已返金额共用 `canViewMembership`；键不存在时投影为 null。
  final CustomerProjection<DateTime?>? membershipExpiresOn;
  final CustomerProjection<String?>? benefitsReturnedAmount;

  /// 两个统计各有独立查看授权；未授权时投影为 null，界面上不构建字段。
  final CustomerProjection<int>? activityParticipationCount;
  final CustomerProjection<int>? noWinCount;

  /// 会员身份只由到期日和传入的业务日期派生，当前页面不单独展示身份行。
  bool isMemberOn(DateTime businessDate) {
    final DateTime? expiresOn = membershipExpiresOn?.value;
    if (expiresOn == null) return false;
    final DateTime day = BusinessTime.dateOnly(businessDate);
    final DateTime expiry = BusinessTime.dateOnly(expiresOn);
    return !expiry.isBefore(day);
  }
}

typedef CustomerInput = ({
  String name,
  CustomerType customerType,
  String? contactName,
  String? contactPhone,
  String? address,
  String? notes,
  DateTime? membershipExpiresOn,
  String? benefitsReturnedAmount,
  int activityParticipationCount,
  int noWinCount,
});

final class CustomerUserAccess {
  const CustomerUserAccess({
    this.canViewContact = false,
    this.canViewAddress = false,
    this.canViewNotes = false,
    this.canViewMembership = false,
    this.canViewActivityParticipationCount = false,
    this.canViewNoWinCount = false,
  });

  final bool canViewContact;
  final bool canViewAddress;
  final bool canViewNotes;
  final bool canViewMembership;
  final bool canViewActivityParticipationCount;
  final bool canViewNoWinCount;

  CustomerUserAccess copyWith({
    bool? canViewContact,
    bool? canViewAddress,
    bool? canViewNotes,
    bool? canViewMembership,
    bool? canViewActivityParticipationCount,
    bool? canViewNoWinCount,
  }) => CustomerUserAccess(
    canViewContact: canViewContact ?? this.canViewContact,
    canViewAddress: canViewAddress ?? this.canViewAddress,
    canViewNotes: canViewNotes ?? this.canViewNotes,
    canViewMembership: canViewMembership ?? this.canViewMembership,
    canViewActivityParticipationCount:
        canViewActivityParticipationCount ??
        this.canViewActivityParticipationCount,
    canViewNoWinCount: canViewNoWinCount ?? this.canViewNoWinCount,
  );
}

typedef CustomerUser = ({
  int userId,
  String? name,
  CustomerUserAccess access,
  DateTime createdAt,
  DateTime? revokeAt,
});

/// 收回时间 picker 的最早可选分钟（本地时刻）：
/// created_at 的秒或毫秒非零时向上取整到下一分钟，恰好整分钟取该分钟。
DateTime earliestRevokeMinute(DateTime createdAt) {
  final local = createdAt.toLocal();
  final minute = DateTime(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
  );
  if (local.second == 0 && local.millisecond == 0 && local.microsecond == 0) {
    return minute;
  }
  return minute.add(const Duration(minutes: 1));
}

/// 授权维护写失败的状态分流：404/409/400 各给出明确文案，其余返回 null。
String? revokeWriteFailureMessage(Object failure) {
  final status = failure is AppFailure ? failure.statusCode : null;
  return switch (status) {
    409 => '已有授权，请编辑现有记录',
    404 => '授权已收回，请重新添加',
    400 => '收回时间无效',
    _ => null,
  };
}

abstract final class CustomerFieldLimits {
  static const keyword = 128;
  static const name = 128;
  static const contactName = 64;
  static const contactPhone = 11;
  static const address = 512;
  static const notes = 2000;
  static const liaisonContent = 4000;
  static const amountIntegerDigits = 16;
  static const amountFractionDigits = 2;
  static const maxCount = 2147483647;

  static final RegExp phonePattern = RegExp(r'^1[3-9][0-9]{9}$');
  static final RegExp amountPattern = RegExp(
    r'^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$',
  );
  static final RegExp countPattern = RegExp(r'^[0-9]+$');
  static final RegExp datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  static String? validationError(
    String value,
    int max, {
    bool required = false,
  }) {
    if (value.runes.length > max) return '最多输入 $max 个字符';
    if (required && value.trim().isEmpty) return '不能为空';
    return null;
  }

  /// 客户电话与人员手机号同规则：trim 后空允许，非空必须为 11 位大陆手机号。
  static String? phoneError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!phonePattern.hasMatch(trimmed)) return '请输入 11 位手机号';
    return null;
  }

  /// 对接正文：trim 后必须 1..4000 码点，与服务端口径一致（先 trim 再计长度）。
  static String? liaisonContentError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '不能为空';
    if (trimmed.runes.length > liaisonContent) return '最多输入 4000 个字符';
    return null;
  }

  /// 列表/详情只展示服务端值，不自行补格式；表单提交前用本方法静态拦截。
  /// trim 后再计长度，和服务端一致；原始空格不触发超限。
  static String? contactPhoneError(String value) {
    final trimmed = value.trim();
    if (trimmed.runes.length > contactPhone) return '最多输入 11 个字符';
    return phoneError(trimmed);
  }

  /// 金额允许空；非空必须非负、最多 16 位整数和 2 位小数。
  static String? amountError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!amountPattern.hasMatch(trimmed)) {
      return '金额必须非负，最多 16 位整数和 2 位小数';
    }
    return null;
  }

  /// 次数允许空（提交按 0）；非空必须是十进制非负整数。
  static String? countError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    if (!countPattern.hasMatch(trimmed)) return '次数必须为非负整数';
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed > maxCount) return '次数超出范围';
    return null;
  }

  /// 到期日允许空；非空必须是严格 `YYYY-MM-DD` 的合法日历日。
  static String? dateError(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final match = datePattern.firstMatch(trimmed);
    if (match == null) return '日期格式应为 YYYY-MM-DD';
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final parsed = DateTime.utc(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return '请输入合法日期';
    }
    return null;
  }

  static DateTime? parseDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || dateError(trimmed) != null) return null;
    final match = datePattern.firstMatch(trimmed)!;
    return DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  static String dateText(DateTime? value) {
    if (value == null) return '';
    String two(int part) => part.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-${two(value.month)}-${two(value.day)}';
  }

  static int parseCount(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 0;
    return int.tryParse(trimmed) ?? 0;
  }
}
