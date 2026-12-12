/// 视图页数据读取端口（应用层）与失败类型。
///
/// 为什么是「端口」而不是生成的 API 客户端：业务 OpenAPI 当前没有任何
/// paths/schemas，手写端点或请求 DTO 等于凭空发明契约（AGENT-INSTRUCTIONS 第 4 条）。
/// 本页只声明**它需要读到什么**（某日期范围内的任务），由真实适配层在服务端契约
/// 导出后实现。默认实现 [UnavailableCalendarRepository] 真实抛
/// [CalendarUnavailable] —— 空结果、假数据、假成功都被明确禁止。
library;

import 'calendar_models.dart';
import '../../../core/ui/load_coordinator.dart' show LoadTimeout;

/// 失败类别。页面据此给出不同文字：不可用、无权限、超时、其他失败。
enum CalendarFailureKind {
  /// 真实后端适配尚未接入（当前默认状态）。
  unavailable,

  /// 没有访问权限（服务端已给出拒绝）。
  denied,

  /// 读取达到共用请求层的有限超时。
  timeout,

  /// 网络或 TLS 连接失败。
  network,

  /// 其他读取失败（服务端错误、网络错误等）。
  unknown,
}

/// 「后端业务契约尚未接入」这一真实状态的显式异常。
class CalendarUnavailable implements Exception {
  const CalendarUnavailable([
    this.message =
        '业务接口尚未接入：服务端 OpenAPI 还没有视图页所需的 '
        'paths/schemas，日历不会用模拟数据或假成功替代真实读取。',
    this.code = 'BACKEND_UNAVAILABLE',
  ]);

  final String message;

  /// 稳定标识，便于集成检查区分「未接入」与其他失败。
  final String code;

  @override
  String toString() => 'CalendarUnavailable($code): $message';
}

/// 读取失败 —— 带可呈现的中文说明与稳定错误码。
///
/// 不吞异常、不把失败降级成空结果：失败与真实空结果是两种不同状态。
class CalendarFailure implements Exception {
  const CalendarFailure(this.kind, this.message, {this.code});

  final CalendarFailureKind kind;

  /// 诊断用的失败说明（可含技术原因，供日志、测试与联调定位）。
  ///
  /// **不直接呈现给用户**：产品界面一律使用 [userMessage] 的普通说法，
  /// 不向用户讲接口、契约、适配器一类实现细节。
  final String message;

  /// 后端稳定错误码（如 `FORBIDDEN`、`INTERNAL_ERROR`）；未接入时为 null。
  final String? code;

  /// 可直接呈现给用户的失败说明 —— 只讲「现在读不到、可以怎么办」。
  ///
  /// 与 [message] 分工明确：诊断细节留在 [message]，产品提示用这里。
  String get userMessage {
    switch (kind) {
      case CalendarFailureKind.unavailable:
        return '任务暂时读不到，请稍后重试';
      case CalendarFailureKind.denied:
        return '没有访问权限，无法查看这段时间的任务';
      case CalendarFailureKind.timeout:
        return '读取超时，请重试';
      case CalendarFailureKind.network:
        return '网络连接失败，请重试';
      case CalendarFailureKind.unknown:
        return '读取失败，请重试';
    }
  }

  /// 把任意异常归一成可呈现的失败，避免页面各处自行 `catch` 出不同文案。
  static CalendarFailure from(Object error) {
    if (error is CalendarFailure) return error;
    if (error is LoadTimeout) {
      return CalendarFailure(CalendarFailureKind.timeout, error.toString());
    }
    if (error is CalendarUnavailable) {
      return CalendarFailure(
        CalendarFailureKind.unavailable,
        error.message,
        code: error.code,
      );
    }
    return CalendarFailure(CalendarFailureKind.unknown, '读取失败：$error');
  }

  @override
  String toString() =>
      'CalendarFailure(${kind.name}${code == null ? '' : ', $code'}): $message';
}

/// 视图页的任务读取端口。
///
/// 实现责任（不在本页重复实现）：
///
/// * **过滤**：按调用场景确定集合 —— 只取「我是有效关联人（包括本人创建）、且状态为
///   进行中、待验收或已完成」的任务日期范围查询，待审核与已驳回不进集合，也不把日志计入；
/// * **日期归属**：任务覆盖 `[开始日, 结束日]` 的每一天（跨天任务在该范围内每天可见）；
/// * **排序**：按 `backend--task` 已确认口径 —— ① 进行中先于已完成
///   ② 结束时间近者先 ③ 创建时间新者先 ④ 任务 id 兜底；页面不重排。
///
/// 未连接真实后端时**必须显式失败**，不得返回空列表冒充成功。
abstract interface class FieldCalendarRepository {
  /// 读取与 [query] 日期范围有交集的任务。
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  });
}

/// 未连接真实业务契约时的默认实现：任何读取都真实失败。
///
/// 这不是「测试替身」，而是当前依赖状态的真实呈现：没有适配器就没有数据，
/// 页面因此显示失败与重试，而不是看起来像成功的空日历。
class UnavailableCalendarRepository implements FieldCalendarRepository {
  const UnavailableCalendarRepository();

  /// 统一的失败原因，便于测试与集成检查断言同一条说明。
  static const CalendarUnavailable unavailable = CalendarUnavailable();

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async => throw unavailable;
}
