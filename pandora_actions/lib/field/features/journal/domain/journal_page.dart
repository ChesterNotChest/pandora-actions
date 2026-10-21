import 'package:flutter/foundation.dart';

/// 一页分页结果（页面视图数据，不是 API DTO）。
///
/// [hasMore] 必须来自后端显式判据：末页不以「本页条数少于 pageSize」猜测，
/// 否则并发新增/删除会让列表提前结束或反复请求同一页。
@immutable
class JournalPage<T> {
  const JournalPage({required this.items, required this.hasMore, this.total});

  /// 空页（仍是**成功**结果，不是失败）。
  const JournalPage.empty()
    : items = const <Never>[],
      hasMore = false,
      total = 0;

  /// 本页条目。
  final List<T> items;

  /// 是否还有下一页（后端显式给出）。
  final bool hasMore;

  /// 总数（后端可选给出）。
  final int? total;

  @override
  String toString() => 'JournalPage(${items.length} 条, hasMore: $hasMore)';
}
