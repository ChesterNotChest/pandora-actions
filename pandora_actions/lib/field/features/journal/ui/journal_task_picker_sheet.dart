import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import '../state/journal_task_picker_controller.dart';
import 'journal_layout.dart';

/// 引用任务的选择列表（日志页内的子流程，不是新的顶层入口）。
///
/// 规格「可以关联任务」：日志通过**手动引用**把已有任务加入当天日志。
/// 候选是本人有效关联且可查看的任务（分页），跨分页保留勾选；确认只回写
/// 当天日志的草稿，保存仍由日志页的保存动作完成，不在这里伪装成已保存。
class JournalTaskPickerSheet extends StatefulWidget {
  const JournalTaskPickerSheet({
    super.key,
    required this.repository,
    this.initiallySelected = const <JournalTaskRef>[],
  });

  /// 读取候选任务的数据端口（与日志页共享同一实例）。
  final JournalRepository repository;

  /// 进入时就已引用的任务（预勾选）。
  final List<JournalTaskRef> initiallySelected;

  /// 弹出选择列表；确认返回勾选结果，取消返回 null（不改变原引用）。
  static Future<List<JournalTaskRef>?> show(
    BuildContext context, {
    required JournalRepository repository,
    List<JournalTaskRef> initiallySelected = const <JournalTaskRef>[],
  }) {
    return showModalBottomSheet<List<JournalTaskRef>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) => JournalTaskPickerSheet(
        repository: repository,
        initiallySelected: initiallySelected,
      ),
    );
  }

  @override
  State<JournalTaskPickerSheet> createState() => _JournalTaskPickerSheetState();
}

class _JournalTaskPickerSheetState extends State<JournalTaskPickerSheet> {
  late final JournalTaskPickerController _picker = JournalTaskPickerController(
    repository: widget.repository,
    initiallySelected: widget.initiallySelected,
    pageSize: JournalLayout.taskCandidatePageSize,
  );

  final ScrollController _scrollController = ScrollController();
  bool _loadMoreScheduled = false;

  @override
  void initState() {
    super.initState();
    // 进入本流程才读取候选：不在日志主页面预取（SPEC：未进入不预取）。
    scheduleMicrotask(() => _picker.loadInitialIfNeeded());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _picker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: ListenableBuilder(
        listenable: _picker,
        builder: (BuildContext context, Widget? child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text('引用任务', style: text.section)),
                Text('已选 ${_picker.selectedCount} 条', style: text.dense),
                PaperIconButton(
                  glyph: PaperGlyph.close,
                  semanticLabel: '关闭引用任务选择',
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Expanded(child: _buildBody(context)),
            const SizedBox(height: AppSpace.xs),
            _buildFooterActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return AsyncRegion(
      phase: _asyncPhase,
      loadingLabel: '正在读取可引用任务',
      errorMessage: _picker.failureMessage,
      deniedMessage: _picker.failureMessage ?? '当前账号没有查看本人关联任务的权限，无法引用任务。',
      emptyTitle: '没有可引用的任务',
      emptyMessage: '已引用的任务会保留；只有与本人有效关联且可查看的任务才能新增引用。',
      onRetry: () => _picker.retry(),
      child: _buildList(context),
    );
  }

  AsyncPhase get _asyncPhase {
    switch (_picker.phase) {
      case JournalTaskPickerPhase.loading:
        return AsyncPhase.loading;
      case JournalTaskPickerPhase.ready:
        return AsyncPhase.ready;
      case JournalTaskPickerPhase.empty:
        return AsyncPhase.empty;
      case JournalTaskPickerPhase.denied:
        return AsyncPhase.denied;
      case JournalTaskPickerPhase.failed:
        return AsyncPhase.failed;
    }
  }

  Widget _buildList(BuildContext context) {
    final List<JournalTaskRef> items = _picker.items;
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        final ScrollMetrics metrics = notification.metrics;
        _picker.onViewportChanged(metrics.pixels, metrics.viewportDimension);
        return false;
      },
      child: ListView.builder(
        key: const Key('journal-task-picker-list'),
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        itemCount: items.length + 1,
        itemBuilder: (BuildContext context, int index) {
          if (index >= items.length) return _buildListFooter();
          return _buildTaskRow(context, items[index]);
        },
      ),
    );
  }

  Widget _buildListFooter() {
    if (_picker.hasMore && _picker.error == null) {
      // 末尾条目进入构建 = 视口已覆盖到已加载数据的末尾附近 → 按需加载下一页。
      _scheduleLoadMore();
    }
    return PaperListFooter(
      isLoading: _picker.isLoadingNext,
      error: _picker.failureMessage,
      hasMore: _picker.hasMore,
      onRetry: () => _picker.retry(),
      endLabel: '没有更多可引用的任务了',
    );
  }

  void _scheduleLoadMore() {
    if (_loadMoreScheduled) return;
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration elapsed) {
      _loadMoreScheduled = false;
      if (!mounted) return;
      if (!_picker.hasMore || _picker.error != null || _picker.isLoadingNext) {
        return;
      }
      unawaited(_picker.loadMore());
    });
  }

  Widget _buildTaskRow(BuildContext context, JournalTaskRef task) {
    final AppTextStyles text = AppTheme.text(context);
    final bool selected = _picker.isSelected(task.taskId);
    return GestureDetector(
      key: ValueKey<String>('journal-task-option-${task.taskId}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _picker.toggle(task),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: Row(
          children: <Widget>[
            // 复选框是「复选框 + 标签」的整行组件，内部含 `Expanded`：
            // 嵌进本行时必须给它**有界宽度**，否则其内部 `Expanded` 收到无界宽度，
            // 每帧都会抛布局错误（有非零 flex 却收到无界宽度）。
            SizedBox(
              width: 64,
              child: PaperCheckboxField(
                value: selected,
                onChanged: (bool? value) {
                  _picker.toggle(task);
                },
                label: null,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  OverflowText(
                    task.title,
                    style: text.body,
                    semanticsLabel: '任务 ${task.title}${selected ? '（已选）' : ''}',
                  ),
                  const SizedBox(height: AppSpace.xxs),
                  if (task.status != null)
                    TaskStatusChip(status: task.status!, compact: true)
                  else
                    Text(task.statusLabel, style: text.dense),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterActions(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('确认只更新当天日志的草稿；保存仍由日志页的保存动作完成。', style: text.dense),
        const SizedBox(height: AppSpace.xs),
        Row(
          children: <Widget>[
            Expanded(
              child: PaperButton(
                label: '取消',
                variant: PaperButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: PaperButton(
                key: const Key('journal-task-picker-confirm'),
                label: '确认引用',
                onPressed: () => Navigator.of(context).pop(_picker.selection),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
