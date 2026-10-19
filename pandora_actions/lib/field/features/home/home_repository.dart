/// 主页数据读取端口（应用层）与失败类型。
///
/// 为什么是「端口」而不是生成的 API 客户端：页面与服务端传输类型需要隔离，
/// 手写端点或请求 DTO 等于凭空发明契约（AGENT-INSTRUCTIONS 第 4 条）。
/// 因此本页只声明**它需要读到什么**（四个板块各自的视图数据）：默认实现
/// [UnconnectedFieldHomeRepository] 对四个读取都真实抛 [FieldHomeUnavailable]，
/// 不返回空结果、不返回演示数据、也不假装成功。
///
/// 页面文字规则（产品可见，避免实现细节外泄）：
///
/// * 页面只显示 [FieldHomeFailure.userMessage]：一句普通用户能懂的话
///   （服务暂时不可用 / 读取失败请重试），**不出现**接口、契约、OpenAPI、mock/模拟数据、
///   异常类名或堆栈；
/// * [FieldHomeFailure.code] 与 [FieldHomeFailure.cause] 只服务诊断（日志、测试断言），
///   永远不渲染到页面。
library;

import 'package:flutter/foundation.dart';

import 'home_models.dart';

/// 失败类别。页面据此给出不同文字：不可用、无权限、超时、其他失败。
enum HomeFailureKind {
  /// 真实数据源尚未接入（当前默认状态）。
  unavailable,

  /// 没有访问权限（服务端已给出拒绝）。
  denied,

  /// 读取达到共用请求层的有限超时。
  timeout,

  /// 其他读取失败（服务端错误、网络错误等）。
  unknown,
}

/// 读取失败 —— 产品文字与诊断信息分开承载。
///
/// 不吞异常、不把失败降级成空结果：失败与真实空结果是两种不同状态。
@immutable
class FieldHomeFailure implements Exception {
  const FieldHomeFailure(this.kind, this.userMessage, {this.code, this.cause});

  /// 失败类别。
  final HomeFailureKind kind;

  /// **面向用户**的失败说明 —— 页面唯一会显示的失败文字。
  ///
  /// 只写普通用户能懂的话；实现细节（接口、契约、异常、堆栈）一律不放这里。
  final String userMessage;

  /// 稳定错误码（如 `FORBIDDEN`、`BACKEND_UNAVAILABLE`、`TIMEOUT`）：**诊断用**，不进页面。
  final String? code;

  /// 原始异常或技术细节：**诊断用**（日志与测试断言），不进页面。
  final Object? cause;

  /// 数据源不可用时的产品文字。
  static const String unavailableMessage = '服务暂时不可用，请稍后重试。';

  /// 其他读取失败时的产品文字（不含任何异常内容）。
  static const String unknownMessage = '读取失败，请稍后重试。';

  /// 无权限时的产品文字。
  static const String deniedMessage = '没有查看这些内容的权限。';

  /// 把任意异常归一成**可呈现**的失败，避免页面各处自行 `catch` 出不同文案。
  ///
  /// 未识别的异常只给一句产品文字：原文、类名与堆栈只进 [cause]，不拼进页面文字。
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

  /// 诊断字符串（含 code/cause）：只供日志与测试，不作为页面文字。
  @override
  String toString() =>
      'FieldHomeFailure(${kind.name}${code == null ? '' : ', $code'})'
      '${cause == null ? '' : ' cause=$cause'}: $userMessage';
}

/// 「真实数据源尚未接入本客户端」这一当前状态的显式异常。
///
/// 它是**诊断对象**：默认仓库用它失败；测试替身与未来的真实适配器都不需要它。
/// [detail] 可以写技术细节（接口、契约、生成客户端），因为它只出现在日志与测试断言里；
/// 页面文字由 [FieldHomeFailure.from] 映射成 [FieldHomeFailure.unavailableMessage]，
/// 不会渲染这里的内容。
class FieldHomeUnavailable implements Exception {
  const FieldHomeUnavailable({
    this.detail = '业务数据源尚未接入本客户端（等待服务端派生契约导出）。',
    this.code = 'BACKEND_UNAVAILABLE',
  });

  /// 技术细节：**只用于诊断**，不渲染到页面。
  final String detail;

  /// 稳定标识，便于集成检查区分「未接入」与其他失败。
  final String code;

  @override
  String toString() => 'FieldHomeUnavailable($code): $detail';
}

/// 主页四格的数据读取端口。
///
/// 每个方法对应**一格**，互不依赖：一格失败不得阻止其他格展示（规格
/// 「四格分别呈现读取状态且不互相替代」）。
///
/// 排序与过滤责任划分（见 `.cache/frontend-implementation/contracts/frontend--field-home.md`）：
///
/// * 公司目标：按管理端配置顺序返回**进行中**目标，最多十条（不变）；
/// * 右上（端口名沿用 `loadCompanyTopTasks`，含义已更新）：与本人关联、
///   截止日为今天或未来、最近的十条任务；通过专用 upcoming-home 端点读取。
///   排序由端点保证（截止时间升序、同一时间按任务 id 兜底），页面只过滤
///   无效/过期日期并取十条上限，不扫描任务全量、不重排左下；
/// * 左下「个人十大任务」：可见标题已更名，但数据仍是本人关联任务前十条；
///   由服务端按 `backend--task` 已确认口径排序，页面**不重复实现比较键**
///   （不按优先级、不按紧急程度、不再排一次）；
/// * 右下（端口名沿用 `loadRecentJournals`，含义已更新）：本人**今天**的单条
///   日志；不返回历史补位。查询日期按东八区业务日。
///
/// 实现必须在未连接真实后端时**显式失败**（抛 [FieldHomeUnavailable]），
/// 不得返回空列表冒充成功，也不得返回任何演示数据。
abstract interface class FieldHomeRepository {
  /// 左上：管理端设置的公司十大目标（配置顺序，最多十条）。
  Future<List<HomeGoalSummary>> loadCompanyGoals();

  /// 右上：与本人关联、截止日今天或未来、最近的十条任务（自动，不再由
  /// 管理端手选）。端口名保留历史名称，但不再有显示开关或配置顺序。
  Future<List<HomeTaskSummary>> loadCompanyTopTasks();

  /// 左下「个人十大任务」：可见标题已更名，但数据仍为本人关联任务前十条
  /// （服务端已排序；本页不重排、不补足）。与右上互不复用，取数与排序保持不变。
  Future<List<HomeTaskSummary>> loadMyRelatedTasks();

  /// 右下：本人今天的单条日志（不拿历史补位）。端口名保留历史名称。
  Future<List<HomeJournalSummary>> loadRecentJournals();
}

/// 未连接真实数据源时的默认实现：**每个读取都真实失败**。
///
/// 这不是「测试替身」，而是当前依赖状态的真实呈现：没有适配器就没有数据，
/// 页面因此显示「服务暂时不可用」与重试入口，而不是看起来像成功的空列表。
class UnconnectedFieldHomeRepository implements FieldHomeRepository {
  const UnconnectedFieldHomeRepository();

  /// 统一的失败原因（诊断对象），便于测试与集成检查断言同一条。
  static const FieldHomeUnavailable unavailable = FieldHomeUnavailable();

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async => throw unavailable;

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() async =>
      throw unavailable;

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() async => throw unavailable;

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() async =>
      throw unavailable;
}
