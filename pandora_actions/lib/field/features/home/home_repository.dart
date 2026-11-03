/// 主页顶部公司摘要读取端口（应用层）与失败类型。
///
/// 首页只读取公司目标与公司十大重要事项。个人十大任务和今天日志已有独立
/// 页面与端口，首页不再声明、请求或缓存它们。
library;

import 'package:flutter/foundation.dart';

import 'home_models.dart';

/// 失败类别。页面据此给出不同文字：不可用、无权限、超时、其他失败。
enum HomeFailureKind { unavailable, denied, timeout, unknown }

/// 读取失败 —— 产品文字与诊断信息分开承载。
@immutable
class FieldHomeFailure implements Exception {
  const FieldHomeFailure(this.kind, this.userMessage, {this.code, this.cause});

  final HomeFailureKind kind;
  final String userMessage;
  final String? code;
  final Object? cause;

  static const String unavailableMessage = '服务暂时不可用，请稍后重试。';
  static const String unknownMessage = '读取失败，请稍后重试。';
  static const String deniedMessage = '没有查看这些内容的权限。';

  static FieldHomeFailure from(Object? error) {
    if (error is FieldHomeFailure) return error;
    if (error is FieldHomeUnavailable) {
      return FieldHomeFailure(
        HomeFailureKind.unavailable,
        unavailableMessage,
        code: error.code,
        cause: error,
      );
    }
    return FieldHomeFailure(
      HomeFailureKind.unknown,
      unknownMessage,
      cause: error,
    );
  }

  @override
  String toString() =>
      'FieldHomeFailure(${kind.name}${code == null ? '' : ', $code'})'
      '${cause == null ? '' : ' cause=$cause'}: $userMessage';
}

/// 真实数据源尚未接入本客户端时的显式异常。
class FieldHomeUnavailable implements Exception {
  const FieldHomeUnavailable({
    this.detail = '业务数据源尚未接入本客户端。',
    this.code = 'BACKEND_UNAVAILABLE',
  });

  final String detail;
  final String code;

  @override
  String toString() => 'FieldHomeUnavailable($code): $detail';
}

/// 主页两个公司摘要的数据读取端口。
abstract interface class FieldHomeRepository {
  /// 管理端设置的公司十大目标（进行中，配置顺序，最多十条）。
  Future<List<HomeGoalSummary>> loadCompanyGoals();

  /// 本人有效关联、仅进行中、截止日今天或未来、最近的十条公司任务。
  Future<List<HomeTaskSummary>> loadCompanyTopTasks();
}

/// 未连接真实数据源时的默认实现：每个读取都真实失败。
class UnconnectedFieldHomeRepository implements FieldHomeRepository {
  const UnconnectedFieldHomeRepository();

  static const FieldHomeUnavailable unavailable = FieldHomeUnavailable();

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async => throw unavailable;

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() async =>
      throw unavailable;
}
