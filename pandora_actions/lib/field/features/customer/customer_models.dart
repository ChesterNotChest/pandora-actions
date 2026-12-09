import 'package:pandora_actions/core/errors/app_failure.dart';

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

enum CustomerType { enterprise, ordinary }

typedef CustomerContact = ({String? contactName, String? contactPhone});
typedef CustomerBenefit = ({
  int relationId,
  int membershipId,
  String name,
  String benefitsContent,
  DateTime updatedAt,
});
typedef MembershipDefinition = ({int id, String name, String benefitsContent});

/// 客户对接记录：服务端返回完整正文与作者投影，折叠只是本地展示状态。
typedef CustomerLiaison = ({
  int id,
  int customerId,
  int authorUserId,
  String authorName,
  DateTime liaisonAt,
  String content,
});

final class CustomerView {
  const CustomerView({
    required this.id,
    required this.name,
    required this.type,
    this.contact,
    this.address,
    this.notes,
    this.membershipBenefits,
  });

  final int id;
  final String name;
  final CustomerType type;
  final CustomerProjection<CustomerContact?>? contact;
  final CustomerProjection<String?>? address;
  final CustomerProjection<String?>? notes;
  final CustomerPage<CustomerBenefit>? membershipBenefits;
}

typedef CustomerInput = ({
  String name,
  CustomerType customerType,
  String? contactName,
  String? contactPhone,
  String? address,
  String? notes,
});

final class CustomerUserAccess {
  const CustomerUserAccess({
    this.canViewContact = false,
    this.canViewAddress = false,
    this.canViewNotes = false,
    this.canViewMembership = false,
  });

  final bool canViewContact;
  final bool canViewAddress;
  final bool canViewNotes;
  final bool canViewMembership;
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
  static const membershipName = 64;
  static const benefitsContent = 4000;

  static final RegExp phonePattern = RegExp(r'^1[3-9][0-9]{9}$');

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

  /// 列表/详情只展示服务端值，不自行补格式；表单提交前用本方法静态拦截。
  /// trim 后再计长度，和服务端一致；原始空格不触发超限。
  static String? contactPhoneError(String value) {
    final trimmed = value.trim();
    if (trimmed.runes.length > contactPhone) return '最多输入 11 个字符';
    return phoneError(trimmed);
  }
}
