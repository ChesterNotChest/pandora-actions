import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_picker_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_task_row.dart';

/// 任务选择列表：本人全部有效关联且可查看的任务（含已入选条目）。
///
/// * 列表只做**选择**：点击复选框或标题即勾选/取消，不在此处跳详情（避免选择时误跳）；
/// * 已入选条目**不被过滤**，进入时预先勾选（预勾选状态由控制器持有，跨分页保留）；
/// * 分页交给公共 [PagedListView]：按视口可见需求加载、失败重试、已到末尾各按
///   公共合同执行，本页不自建第二套分页与页脚；
/// * 十条上限只约束勾选结果，不影响本列表的加载与可达性。
class PersonalTopTasksPickerView extends StatelessWidget {
  const PersonalTopTasksPickerView({
    super.key,
    required this.picker,
    required this.isVisible,
  });

  final PersonalTopTaskPickerController picker;

  /// 页面可见性：不可见时不请求、不呈现加载动画。
  final bool isVisible;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const Key('personal-top-tasks-candidate-list'),
      child: PagedListView<PersonalTopTaskSummary>(
        controller: picker.pages,
        isVisible: isVisible,
        padding: EdgeInsets.zero,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(height: AppSpace.xs),
        itemBuilder:
            (BuildContext context, PersonalTopTaskSummary task, int index) {
              return _CandidateRow(
                task: task,
                selected: picker.isSelected(task.taskId),
                onToggle: () {
                  picker.toggle(task.taskId);
                },
              );
            },
      ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.task,
    required this.selected,
    required this.onToggle,
  });

  /// 复选框列宽：公共 `PaperCheckboxField` 内部用 `Row`+`Expanded` 排标签，
  /// 需要**有界宽度**（放进 `Row` 的非 flex 位置会抛
  /// 「RenderFlex children have non-zero flex but incoming width constraints are unbounded」）。
  static const double checkboxWidth = 64;

  final PersonalTopTaskSummary task;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = colors.tagTint(task.tagColorHex);
    final Color ink = AppColors.readableInk(fill, colors.ink);
    // 复选框直接压在标签行底色上：未选框轮廓与已选勾都按该最终底色取可见色。
    final Color checkInk = AppColors.readableInk(ink, fill);
    return PaperCard(
      key: ValueKey<String>('personal-top-tasks-candidate-item-${task.taskId}'),
      color: fill,
      // 选中用「重点轮廓」这种形状差异标记，不靠颜色单独表意；
      // 复选框本身的勾形与上方的已选计数同样是非颜色线索。
      emphasized: selected,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xxs,
      ),
      child: MergeSemantics(
        child: Row(
          children: <Widget>[
            SizedBox(
              width: checkboxWidth,
              child: CheckboxTheme(
                data: CheckboxThemeData(
                  side: BorderSide(color: ink, width: AppStroke.strong),
                  fillColor: WidgetStateProperty.resolveWith(
                    (Set<WidgetState> states) =>
                        states.contains(WidgetState.selected)
                        ? ink
                        : Colors.transparent,
                  ),
                  checkColor: WidgetStatePropertyAll(checkInk),
                ),
                child: PaperCheckboxField(
                  key: Key('personal-top-tasks-candidate-check-${task.taskId}'),
                  value: selected,
                  // 可空布尔：公共复选框以此表达「未选 / 已选」。
                  onChanged: (bool? _) => onToggle(),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              // 与已选名单同一信息层级：标题占主行，状态退到下一行，
              // 避免复选框和状态标签把窄屏上的任务名挤成一两个字。
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  OverflowText(
                    task.title,
                    key: Key('personal-top-tasks-candidate-${task.taskId}'),
                    style: text.body.copyWith(color: ink),
                    onTap: onToggle,
                    semanticsLabel:
                        '${task.title}；${selected ? '已选' : '未选'}，点击可切换',
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PersonalTopTaskStatusLabel(task: task),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
