import 'audit_models.dart';
import 'audit_stats_models.dart';

/// 系统日志读取端口（应用层，不是 API DTO）。
///
/// 只有读取；不存在新增、修改、删除、清空或导出方法。权限由服务端按
/// `mng:view:audt` 判定，页面可见性不构成授权。
abstract interface class AdminAuditRepository {
  /// 按筛选与页码读取一页系统日志。
  ///
  /// 空结果是成功的 [AuditPage]，失败必须抛出 [AuditFailure]，不得用空页
  /// 冒充失败，也不得返回占位记录。
  Future<AuditPage> fetch(AuditQuery query);

  /// 读取最近 52 周（364 个业务日）的独立统计；不携带列表筛选。
  Future<AuditStats> fetchStats();

  /// 释放本端口持有的资源；没有资源的实现可以为空操作。
  void close();
}

/// 未连接真实数据源时的默认端口：显式失败，绝不显示假数据。
class UnavailableAdminAuditRepository implements AdminAuditRepository {
  const UnavailableAdminAuditRepository();

  @override
  Future<AuditPage> fetch(AuditQuery query) async {
    throw const AuditFailure(
      AuditFailureKind.backendUnavailable,
      message: '系统日志暂时无法读取，请稍后重试。',
    );
  }

  @override
  Future<AuditStats> fetchStats() async {
    throw const AuditFailure(
      AuditFailureKind.backendUnavailable,
      message: '系统日志统计暂时无法读取，请稍后重试。',
    );
  }

  @override
  void close() {}

  @override
  String toString() => 'UnavailableAdminAuditRepository()';
}
