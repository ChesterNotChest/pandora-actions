import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_models.dart';

/// 把页面自有的读取阶段映射到公共异步区域阶段。
///
/// 空结果是一种**成功**：只有读取成功且确实没有条目时才呈现空态，
/// 读取失败或未连接不得显示成空。
AsyncPhase goalAsyncPhase(GoalListPhase phase, {required bool isEmpty}) {
  return switch (phase) {
    GoalListPhase.idle || GoalListPhase.loading => AsyncPhase.loading,
    GoalListPhase.ready => isEmpty ? AsyncPhase.empty : AsyncPhase.ready,
    GoalListPhase.failed => AsyncPhase.failed,
    GoalListPhase.denied => AsyncPhase.denied,
  };
}
