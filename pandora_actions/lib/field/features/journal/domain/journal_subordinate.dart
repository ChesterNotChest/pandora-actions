import 'package:flutter/foundation.dart';

import '../../annotations/annotation_repository.dart';

/// 下级日志列表的一条记录。
///
/// 与本人历史摘要的区别只在多出创建人姓名与职位名：这张列表要让人分清
/// 「这是谁的日志」，因此服务端随条目给出展示信息，客户端不拿全员目录去猜归属。
///
/// 不是 API DTO，不序列化；真实适配器负责把 `GET /api/journals/subordinates`
/// 的响应映射到这里。
@immutable
class SubordinateJournalSummary {
  final List<TagLabel> tags;
  const SubordinateJournalSummary({
    this.tags = const [],
    required this.id,
    required this.businessDate,
    required this.creatorName,
    this.positionName = '',
    this.preview,
  });

  /// 日志标识，用于打开只读全文。
  final String id;

  /// 业务日期（东八区，日粒度）——列表按它倒序。
  final DateTime businessDate;

  /// 创建人姓名；服务端未给出姓名时为空串，不伪造占位。
  final String creatorName;

  /// 创建人职位名；为空时不显示职位段。
  final String positionName;

  /// 由服务端摘要投影给出的正文摘要；没有就不显示。
  final String? preview;

  /// 「姓名 · 职位」；职位为空时只显示姓名。
  String get authorLabel =>
      positionName.isEmpty ? creatorName : '$creatorName · $positionName';

  @override
  String toString() =>
      'SubordinateJournalSummary($id, $creatorName, '
      '${businessDate.year}-${businessDate.month}-${businessDate.day})';
}
