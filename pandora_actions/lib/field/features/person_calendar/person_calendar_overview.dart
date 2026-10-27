import 'package:flutter/foundation.dart';

import '../ai/completion_percent.dart' as completion;

/// 目标员工月概览：只含页面允许展示的最小资料与计数。
///
/// 服务端只返回 `userId/name/phone/email/month/completed/executable/applicable`，
/// 不返回身份证号、生日、MBTI、`ratePercent` 或完整人员资料。
@immutable
class PersonCalendarOverview {
  const PersonCalendarOverview({
    required this.userId,
    required this.month,
    required this.completed,
    required this.executable,
    required this.applicable,
    this.name,
    this.phone,
    this.email,
  });

  final String userId;
  final DateTime month;
  final int completed;
  final int executable;
  final bool applicable;
  final String? name;
  final String? phone;
  final String? email;

  /// 与 AI 分析同一整数规则；分母为零/不适用时返回 null。
  int? get completionPercent =>
      applicable ? completion.completionPercent(completed, executable) : null;

  bool get hasStatableTasks => applicable && executable > 0;

  @override
  String toString() =>
      'PersonCalendarOverview($userId, ${month.year}-${month.month}, '
      '$completed/$executable, applicable=$applicable)';
}

/// 目标月概览端口；实现必须由服务端 `canViewPersonCalendar` 授权。
abstract interface class PersonCalendarOverviewRepository {
  Future<PersonCalendarOverview> loadOverview(String personId, DateTime month);
}

class UnavailablePersonCalendarOverviewRepository
    implements PersonCalendarOverviewRepository {
  const UnavailablePersonCalendarOverviewRepository();

  @override
  Future<PersonCalendarOverview> loadOverview(
    String personId,
    DateTime month,
  ) async => throw StateError('目标月概览数据暂不可用。');
}
