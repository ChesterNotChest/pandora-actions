import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';

/// 个人名单的入选规则与顺序合并规则。
///
/// 全部是纯函数：控制器与测试直接调用同一份规则，避免「界面拦住了、提交没拦住」
/// 这类只在边界上出现的不一致。
class PersonalTopTasksSelectionRules {
  const PersonalTopTasksSelectionRules._();

  /// 校验一次将要提交的名单顺序。
  ///
  /// 通过返回 `null`；不通过返回**明确文字**（页面必须同时显示文字，不只变色）。
  /// 校验先于任何写入：超过十条或存在重复时整次拒绝，不写入部分条目。
  static String? validate(List<String> orderedTaskIds) {
    final Set<String> seen = <String>{};
    for (final String taskId in orderedTaskIds) {
      if (taskId.trim().isEmpty) {
        return '名单中存在缺少任务标识的条目，本次提交已整体拒绝。';
      }
      if (!seen.add(taskId)) {
        return '同一条任务只能入选一次：本次提交存在重复条目，已整体拒绝。';
      }
    }
    if (seen.length > kPersonalTopTasksMaxCount) {
      return '个人十大任务最多 $kPersonalTopTasksMaxCount 项，'
          '当前 ${seen.length} 项：本次提交已整体拒绝，名单保持不变。';
    }
    return null;
  }

  /// 已选数量文字（标准写法：`已选 3/10`）。
  static String countLabel(int count) => '已选 $count/$kPersonalTopTasksMaxCount';

  /// 勾选第 11 条时的拒绝文字。
  static String limitMessage(String title) =>
      '个人十大任务最多 $kPersonalTopTasksMaxCount 项：'
      '请先取消勾选一项，再加入「$title」。本次勾选未生效。';

  /// 两个名单的任务序列是否一致（顺序敏感）。
  ///
  /// 用于判断草稿相对服务端基线是否有未保存修改：拖动回原位后即回到「未修改」。
  static bool sameOrder(
    List<PersonalTopTaskSummary> a,
    List<PersonalTopTaskSummary> b,
  ) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i].taskId != b[i].taskId) {
        return false;
      }
    }
    return true;
  }

  /// 把本地草稿与最新读取结果对齐。
  ///
  /// * 本地没有未保存修改 → 直接采用读取结果（换设备读到同一份名单与顺序）。
  /// * 本地有未保存修改 → **保留本地顺序**（刷新不得覆盖未保存编辑），
  ///   但读取结果中已不存在的条目会被移除（关联被移除 / 不再可查看），
  ///   于是「关联移除后不再展示、顺序条目一并清除」与「草稿不被覆盖」同时成立；
  ///   读取结果中新出现的条目此时不并入（不擅自改变本人正在编辑的顺序）。
  static List<PersonalTopTaskSummary> reconcile({
    required List<PersonalTopTaskSummary> draft,
    required List<PersonalTopTaskSummary> fresh,
    required bool draftIsDirty,
  }) {
    if (!draftIsDirty) {
      return List<PersonalTopTaskSummary>.unmodifiable(fresh);
    }
    final Map<String, PersonalTopTaskSummary> freshById =
        <String, PersonalTopTaskSummary>{
          for (final PersonalTopTaskSummary entry in fresh) entry.taskId: entry,
        };
    final List<PersonalTopTaskSummary> kept = <PersonalTopTaskSummary>[];
    for (final PersonalTopTaskSummary entry in draft) {
      final PersonalTopTaskSummary? current = freshById[entry.taskId];
      if (current != null) {
        kept.add(current);
      }
    }
    return List<PersonalTopTaskSummary>.unmodifiable(kept);
  }
}
