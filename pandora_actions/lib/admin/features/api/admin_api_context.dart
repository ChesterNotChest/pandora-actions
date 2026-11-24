import 'package:flutter/foundation.dart' show immutable;

import '../../../core/errors/app_failure.dart';
import '../../../core/time/business_time.dart';
import 'admin_api.dart';
import 'admin_contract_api.dart';

/// 当前管理端操作者的会话事实。
///
/// 只承载展示与页面裁剪所需的身份信息；授权仍由服务端判定。职位名来自
/// 服务端签发的会话用户，不是前端按角色名猜出来的。
@immutable
class AdminActor {
  const AdminActor({this.userId, this.displayName, this.positionName});

  const AdminActor.unknown()
    : userId = null,
      displayName = null,
      positionName = null;

  final String? userId;
  final String? displayName;

  /// 服务端职位名（例如「管理员」「部门老总」）。
  final String? positionName;

  bool get isKnown => userId != null && userId!.isNotEmpty;

  @override
  String toString() => 'AdminActor($userId, ${positionName ?? '未知职位'})';
}

/// 管理端 API 上下文：共享请求边界 + 会话事实 + 用户目录缓存。
class AdminApiContext {
  AdminApiContext({
    required this.api,
    AdminActor? actor,
    AdminActor Function()? actorProvider,
    String? Function()? cacheKey,
    BusinessTime? businessTime,
  }) : businessTime = businessTime ?? BusinessTime.fromEnvironment(),
       _actorProvider =
           actorProvider ?? (() => actor ?? const AdminActor.unknown()),
       users = AdminUserDirectory(
         api,
         cacheKey: cacheKey ?? (() => actor?.userId),
       );

  final AdminApi api;

  /// 本次构建的业务时区；所有管理端时刻收发都经它换算。
  final BusinessTime businessTime;

  final AdminActor Function() _actorProvider;
  final AdminUserDirectory users;

  /// 当前会话事实；每次读取都取最新值，避免登录/切换用户后沿用旧快照。
  AdminActor get actor => _actorProvider();
}

/// 管理端读取用户目录的缓存。
///
/// 组织树、目标创建者与任务创建者/关联人都需要「用户 id → 姓名/职位」。
/// 后端把列表分成 `ENABLED` / `DISABLED` 两组（缺省只返回在职），因此这里
/// 按两组分别翻页读取，避免把离职用户当成不存在。空集合是成功的空目录。
class AdminUserDirectory {
  AdminUserDirectory(this._api, {String? Function()? cacheKey})
    : _cacheKey = cacheKey ?? (() => null);

  static const int pageSize = 100;

  final AdminApi _api;
  final String? Function() _cacheKey;
  Future<List<AdminUserRecord>>? _all;
  String? _cachedKey;

  /// 读取全部用户（在职 + 已离职），同一会话内缓存。
  ///
  /// - 会话用户变化时丢弃旧缓存，避免把上一个账号的可见目录带给新账号；
  /// - 读取失败会清理缓存，下一次调用可以重试，而不是永久缓存失败。
  Future<List<AdminUserRecord>> loadAll({bool refresh = false}) {
    final key = _cacheKey();
    if (key != _cachedKey) {
      _cachedKey = key;
      _all = null;
    }
    final existing = _all;
    if (existing != null && !refresh) return existing;
    final future = _loadAll();
    _all = future;
    return future.then(
      (value) => value,
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_all, future)) _all = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  Future<List<AdminUserRecord>> _loadAll() async {
    final groups = await Future.wait([
      _loadStatus('ENABLED'),
      _loadStatus('DISABLED'),
    ]);
    final byId = <int, AdminUserRecord>{};
    for (final group in groups) {
      for (final user in group) {
        byId[user.id] = user;
      }
    }
    final records = byId.values.toList(growable: false)
      ..sort((a, b) => a.id.compareTo(b.id));
    return List<AdminUserRecord>.unmodifiable(records);
  }

  Future<List<AdminUserRecord>> _loadStatus(String status) async {
    final byId = <int, AdminUserRecord>{};
    var page = 0;
    while (true) {
      final data = await adminContractRequest(
        _api,
        'GET',
        '/api/users',
        parameters: {'page': page, 'size': pageSize, 'status': status},
      );
      final result = asJsonMap(data);
      final last = result['last'];
      if (last is! bool) {
        throw AppFailure.malformedResponse(message: '人员目录缺少末页标记，无法安全翻页。');
      }
      for (final value in asJsonList(result['items'] ?? [])) {
        final item = asJsonMap(value);
        final id = requireInt(item['userId'], label: '用户标识');
        final name = optionalString(item['realName']);
        byId[id] = AdminUserRecord(
          id: id,
          username: item['username'] as String? ?? '',
          name: name ?? item['username'] as String? ?? '$id',
          positionName: item['position'] as String?,
          statusName: item['status'] as String?,
          departmentId: item['departmentId'] == null
              ? null
              : requireInt(item['departmentId'], label: '部门标识'),
          teamId: item['teamId'] == null
              ? null
              : requireInt(item['teamId'], label: '团队标识'),
          hasAffiliationContract:
              item.containsKey('departmentId') && item.containsKey('teamId'),
        );
      }
      if (last) break;
      page += 1;
      if (page > 1000) {
        throw AppFailure.malformedResponse(message: '人员目录翻页次数异常，无法确认真实末页。');
      }
    }
    return byId.values.toList(growable: false);
  }

  /// 当前可参与组织维护的候选人员（在职）。
  Future<List<AdminUserRecord>> loadActive() async {
    final all = await loadAll();
    return List<AdminUserRecord>.unmodifiable(
      all.where((user) => user.isEnabled),
    );
  }

  void invalidate() {
    _all = null;
  }
}

@immutable
class AdminUserRecord {
  const AdminUserRecord({
    required this.id,
    required this.username,
    required this.name,
    required this.positionName,
    required this.statusName,
    this.departmentId,
    this.teamId,
    this.hasAffiliationContract = false,
  });

  final int id;
  final String username;
  final String name;
  final String? positionName;
  final String? statusName;
  final int? departmentId;
  final int? teamId;
  final bool hasAffiliationContract;

  bool get isEnabled => (statusName ?? '').trim().toUpperCase() == 'ENABLED';

  @override
  String toString() => 'AdminUserRecord($id, $name)';
}

/// 0 基页号 + 页大小 + 页内跳过条数。
///
/// 领域端口使用 `offset/limit`；后端只接受 `page/size`。当调用方给出的
/// offset 不是 limit 的整数倍时，读取包含该 offset 的那一页并跳过页内前
/// 若干条，而不是把 offset 四舍五入成另一页。
class PageWindow {
  const PageWindow({
    required this.page,
    required this.size,
    required this.skip,
  });

  factory PageWindow.fromOffset(int offset, int limit) {
    if (offset < 0 || limit < 1) {
      throw AppFailure.validation('分页参数不合法。');
    }
    return PageWindow(page: offset ~/ limit, size: limit, skip: offset % limit);
  }

  final int page;
  final int size;
  final int skip;
}

Map<String, dynamic> asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map<String, dynamic>(
      (key, item) => MapEntry(key.toString(), item),
    );
  }
  throw AppFailure.malformedResponse(message: '服务端返回的数据格式无法识别。');
}

List<dynamic> asJsonList(Object? value) {
  if (value is List) return value;
  throw AppFailure.malformedResponse(message: '服务端返回的集合格式无法识别。');
}

int requireInt(Object? value, {required String label}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final parsed = int.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw AppFailure.malformedResponse(message: '$label缺失或格式不正确。');
}

String? optionalString(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

/// 服务端业务日期（yyyy-MM-dd）。
String dateOnlyQuery(DateTime value) {
  String two(int part) => part.toString().padLeft(2, '0');
  return '${value.year.toString().padLeft(4, '0')}-'
      '${two(value.month)}-${two(value.day)}';
}

/// 把 `AppFailure` 的类别转成管理端页面可读的简短类别。
FailureKind failureKindOf(Object error) =>
    error is AppFailure ? error.kind : FailureKind.unknown;

String failureMessageOf(Object error, String fallback) =>
    error is AppFailure ? error.userMessage : fallback;
