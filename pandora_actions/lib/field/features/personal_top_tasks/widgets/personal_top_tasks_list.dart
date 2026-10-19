import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_task_row.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_tasks_add_tile.dart';

/// 已选名单的**单一纵向滚动区**。
///
/// * 只读：普通列表，不渲染编辑控件（规格：只读区域不显示编辑控件）；
/// * 编辑：`ReorderableListView`，只有从左侧三横线把手发起的拖动才重排，
///   行内容上的拖动仍按普通滚动处理；
/// * 编辑：列表 `footer` 是虚线加号的「添加任务」条目。footer 不属于可排序项、
///   不计入名单数量，空名单（0 项）时仍在同一滚动区可达。
///
/// 进入编辑模式后，本控件在首帧布局结束的 post-frame 回调里调用
/// [PersonalTopTasksController.markEditLayoutSettled]，之后把手才接受拖动
/// （规格：进入编辑模式先完成区域切换，之后才接受拖动）。
class PersonalTopTasksList extends StatefulWidget {
  const PersonalTopTasksList({
    super.key,
    required this.controller,
    required this.onOpenDetail,
    required this.onAddTask,
  });

  final PersonalTopTasksController controller;

  /// 点击标题进入既有完整详情页。
  final ValueChanged<String> onOpenDetail;

  /// 点末尾虚线条目进入既有任务选择流程（不是创建任务）。
  final VoidCallback onAddTask;

  @override
  State<PersonalTopTasksList> createState() => _PersonalTopTasksListState();
}

class _PersonalTopTasksListState extends State<PersonalTopTasksList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _armAfterLayoutIfNeeded();
  }

  @override
  void didUpdateWidget(covariant PersonalTopTasksList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _armAfterLayoutIfNeeded();
  }

  void _armAfterLayoutIfNeeded() {
    if (!widget.controller.isEditing || widget.controller.isDragArmed) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      widget.controller.markEditLayoutSettled();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<PersonalTopTaskSummary> items = widget.controller.draft;
    if (!widget.controller.isEditing) {
      return ListView.builder(
        key: const Key('personal-top-tasks-list'),
        controller: _scrollController,
        padding: EdgeInsets.zero,
        itemCount: items.length,
        itemBuilder: (BuildContext context, int index) {
          final PersonalTopTaskSummary task = items[index];
          return Padding(
            key: ValueKey<String>('personal-top-tasks-item-${task.taskId}'),
            padding: const EdgeInsets.only(bottom: AppSpace.xs),
            child: PersonalTopTaskRow(
              task: task,
              onOpenDetail: () => widget.onOpenDetail(task.taskId),
            ),
          );
        },
      );
    }

    return ReorderableListView.builder(
      key: const Key('personal-top-tasks-list'),
      scrollController: _scrollController,
      padding: EdgeInsets.zero,
      buildDefaultDragHandles: false,
      itemCount: items.length,
      // footer 不参与排序、不占任务索引；空名单也渲染，编辑空名单仍能进入选择。
      footer: Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: PersonalTopTasksAddTile(onPressed: widget.onAddTask),
      ),
      onReorderItem: widget.controller.applyReorder,
      onReorderStart: (int index) => widget.controller.announce(
        '已抓起第 ${index + 1} 项：拖动到目标位置后松手，落点以插入缝隙标出。',
      ),
      onReorderEnd: (int index) =>
          widget.controller.announce('松手落点为第 ${index + 1} 项；保存后生效。'),
      proxyDecorator: _dragProxyDecorator,
      itemBuilder: (BuildContext context, int index) {
        final PersonalTopTaskSummary task = items[index];
        return Padding(
          key: ValueKey<String>('personal-top-tasks-item-${task.taskId}'),
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: PersonalTopTaskRow(
            task: task,
            editing: true,
            dragIndex: index,
            dragEnabled: widget.controller.isDragArmed,
            onRemove: () {
              widget.controller.removeAt(index);
            },
            onMoveUp: index > 0
                ? () => widget.controller.moveBy(index, -1)
                : null,
            onMoveDown: index < items.length - 1
                ? () => widget.controller.moveBy(index, 1)
                : null,
            onOpenDetail: () => widget.onOpenDetail(task.taskId),
          ),
        );
      },
    );
  }

  Widget _dragProxyDecorator(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    return _DraggedRowProxy(child: child);
  }
}

/// 被抓起的那一行：以独立浮层 + `2` 像素主文字色轮廓 + 阴影与其它行区分
/// （不只靠颜色）；落点由框架的插入缝隙标出。
class _DraggedRowProxy extends StatelessWidget {
  const _DraggedRowProxy({required this.child});

  /// 供测试断言「拖动中被抓起行确实被标出」。
  static const Key proxyKey = Key('personal-top-tasks-drag-proxy');

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return Material(
      key: proxyKey,
      color: Colors.transparent,
      elevation: 8,
      shadowColor: colors.ink.withValues(alpha: 0.35),
      borderRadius: AppRadius.cardBorder,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.cardBorder,
          border: Border.all(color: colors.ink, width: AppStroke.strong),
        ),
        child: child,
      ),
    );
  }
}
