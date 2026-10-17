import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';

/// 个人十大任务的**应用层端口**。
///
/// 刻意不是 API DTO：这里没有端点、HTTP 方法、查询参数名或响应字段名，也不做序列化。
/// 真实实现由后端派生的生成客户端承担（业务 OpenAPI 当前为空，故本仓只有未连接实现）；
/// 契约到位后新增一个适配器即可，页面与控制器不改。
///
/// 权限与资格由服务端判定（`backend--task` / `backend--task-user`）：本端口只如实
/// 转述「本人有效关联且可查看」的结果，不新增权限规则，也不用创建者身份代替关联资格。
abstract interface class PersonalTopTasksRepository {
  /// 读取本人已保存的个人十大任务名单，按展示顺序。
  ///
  /// 只返回当前仍然有效关联且可查看的任务：关联被移除的任务不返回，页面据此
  /// 不再展示它。尚无任何选择时返回空名单（不是失败）。
  Future<PersonalTopTasksSnapshot> readMyTopTasks();

  /// 按分页读取候选人：本人**全部**有效关联且可查看的任务，含已入选条目。
  ///
  /// [offset] 为已跳过条数，[limit] 为本页上限；末页判据由结果显式给出。
  /// 十条上限不作用于本读取。
  Future<PersonalTopTasksCandidatePage> readCandidates({
    required int offset,
    required int limit,
  });

  /// 原子保存本人名单与展示顺序。
  ///
  /// 整次提交要么全部生效、要么整体失败（超过十条、重复条目、关联失效、无查看权限、
  /// 顺序冲突都属整体失败），失败时不写入任何部分条目。
  /// 成功时返回服务端**已持久化**的名单与顺序：页面据此展示真实结果，不自行宣称成功。
  Future<PersonalTopTasksSnapshot> saveMyTopTasks(List<String> orderedTaskIds);
}

/// 页面可识别的失败类别。
///
/// 与 `standard--backend-server-foundation` 的稳定 code 语义对应，但不含 HTTP 细节：
/// 页面只需要知道「怎么向用户交代」，接口形状由适配器负责。
enum PersonalTopTasksFailureKind {
  /// 尚未连接后端服务（具体业务 API 适配仍按 Q-96 后置）。
  unavailable,

  /// 没有访问权限。
  denied,

  /// 目标任务或关联不存在（例如选中任务已无有效关联）。
  notFound,

  /// 顺序槽冲突或并发版本冲突：整次提交失败，原名单保持。
  conflict,

  /// 校验失败：超过十条、重复条目、顺序超出范围等。
  validation,

  /// 其它未归类失败。
  unknown,
}

/// 页面侧统一失败类型（**不是** API DTO，不参与序列化）。
class PersonalTopTasksFailure implements Exception {
  const PersonalTopTasksFailure({
    required this.kind,
    required this.message,
    this.code,
  });

  /// 尚未连接后端服务。
  const PersonalTopTasksFailure.unavailable([
    this.message = kPersonalTopTasksUnconnectedMessage,
  ]) : kind = PersonalTopTasksFailureKind.unavailable,
       code = null;

  /// 没有访问权限。
  const PersonalTopTasksFailure.denied([this.message = '没有访问该名单的权限。'])
    : kind = PersonalTopTasksFailureKind.denied,
      code = null;

  /// 失败类别。
  final PersonalTopTasksFailureKind kind;

  /// 必须同时呈现给用户的明确文字（失败不得只靠颜色或图标表达）。
  final String message;

  /// 后端稳定 code（如 `VALIDATION_FAILED`）；适配器负责填，本层不猜、不解析。
  final String? code;

  bool get isDenied => kind == PersonalTopTasksFailureKind.denied;

  bool get isUnavailable => kind == PersonalTopTasksFailureKind.unavailable;

  @override
  String toString() => 'PersonalTopTasksFailure(${kind.name}): $message';
}

/// 未连接后端的默认实现：**每个方法都真实失败**。
///
/// 这是本规格明确要求的依赖状态呈现：页面尚未连接真实业务适配器时，页面必须报
/// 「尚未连接」，不得把空结果、占位条目或本地假数据当成成功。
class UnconnectedPersonalTopTasksRepository
    implements PersonalTopTasksRepository {
  const UnconnectedPersonalTopTasksRepository();

  static const PersonalTopTasksFailure failure =
      PersonalTopTasksFailure.unavailable();

  @override
  Future<PersonalTopTasksSnapshot> readMyTopTasks() async {
    throw failure;
  }

  @override
  Future<PersonalTopTasksCandidatePage> readCandidates({
    required int offset,
    required int limit,
  }) async {
    throw failure;
  }

  @override
  Future<PersonalTopTasksSnapshot> saveMyTopTasks(
    List<String> orderedTaskIds,
  ) async {
    throw failure;
  }
}

/// 未连接实现使用的说明文字：写清原因与影响，不含假成功措辞。
const String kPersonalTopTasksUnconnectedMessage =
    '任务服务暂不可用，暂时无法读取或保存个人十大任务，请稍后重试。';
