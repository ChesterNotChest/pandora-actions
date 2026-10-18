import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import '../state/journal_task_picker_controller.dart';
import 'journal_layout.dart';
import 'journal_reference_section.dart';

/// 引用任务选择页（全屏子流程，不新增底部顶层入口）。
///
/// v3 已确认版式：共用 `PageHeader` 返回，顶部始终显示“已选”任务 Tag（与主日志
/// 同一胶囊），候选列表整行可勾选、长标题自然换行、状态与日期为次级信息；
/// 底部确认固定在列表之外，不覆盖最后一个候选。取消（返回）不改草稿，确认只
/// 回写当天草稿；保存仍由日志页完成。
class JournalTaskPickerPage extends StatefulWidget {
  const JournalTaskPickerPage({
    super.key,
    required this.repository,
    this.initiallySelected = const <JournalTaskRef>[],
  });

  /// 读取候选任务的数据端口（与日志页共享同一实例）。
  final JournalRepository repository;

  /// 进入时就已引用的任务（预勾选）。
  final List<JournalTaskRef> initiallySelected;

  /// 打开全屏选择页；确认返回勾选结果，返回键/取消返回 null（不改变原引用）。
  static Future<List<JournalTaskRef>?> show(
    BuildContext context, {
    required JournalRepository repository,
    List<JournalTaskRef> initiallySelected = const <JournalTaskRef>[],
  }) {
    return Navigator.of(
      context,
      rootNavigator: true,
    ).push<List<JournalTaskRef>>(
      MaterialPageRoute<List<JournalTaskRef>>(
        builder: (BuildContext routeContext) => JournalTaskPickerPage(
          repository: repository,
          initiallySelected: initiallySelected,
        ),
      ),
    );
  }

  @override
  State<JournalTaskPickerPage> createState() => _JournalTaskPickerPageState();
}

class _JournalTaskPickerPageState extends State<JournalTaskPickerPage> {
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
    // 进入本流程才读取候选：不在日志主页面预取。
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
    return FieldPageFrame(
      key: const Key('journal-task-picker-page'),
      header: PageHeader(
        contextLabel: '引用到当日日志',
        showBack: true,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      onRefresh: () => _picker.retry(),
      child: ListenableBuilder(
        listenable: _picker,
        builder: (BuildContext context, Widget? child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSelectedHeader(context),
            Expanded(child: _buildBody(context)),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedHeader(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xs,
        AppSpace.fieldPage,
        AppSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('已选 ${_picker.selectedCount} 项', style: text.nav),
          const SizedBox(height: AppSpace.xs),
          if (_picker.selection.isEmpty)
            Text('尚未选择任务，点选下方任务加入引用。', style: text.dense)
          else
            JournalReferenceTagCloud(
              key: const Key('journal-task-picker-selected-tags'),
              references: _picker.selection,
              onRemove: _picker.unselect,
              maxHeight: JournalLayout.pickerSelectedTagMaxHeight,
            ),
          const SizedBox(height: AppSpace.sm),
          Text('本人关联的任务', style: text.dense),
        ],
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.fieldPage),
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
        padding: const EdgeInsets.fromLTRB(
          AppSpace.fieldPage,
          AppSpace.xs,
          AppSpace.fieldPage,
          AppSpace.sm,
        ),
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
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool selected = _picker.isSelected(task.taskId);
    final String? range = _dateRangeLabel(task);
    final String semantics =
        '${task.title}，${task.statusLabel}${range == null ? '' : '，$range'}';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Semantics(
        button: true,
        checked: selected,
        label: semantics,
        hint: selected ? '已选，点按取消' : '点按选择引用',
        child: ExcludeSemantics(
          child: Material(
            color: selected
                ? colors.butter.withValues(alpha: 0.38)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.field),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey<String>('journal-task-option-${task.taskId}'),
              onTap: () => _picker.toggle(task),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.xs,
                  AppSpace.xs,
                  AppSpace.sm,
                  AppSpace.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IgnorePointer(
                        child: Checkbox(
                          value: selected,
                          onChanged: (_) {},
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.xxs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            task.title,
                            key: ValueKey<String>(
                              'journal-task-title-${task.taskId}',
                            ),
                            style: text.body,
                            softWrap: true,
                          ),
                          const SizedBox(height: AppSpace.xxs),
                          Wrap(
                            spacing: AppSpace.xs,
                            runSpacing: AppSpace.xxs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              if (task.status != null)
                                TaskStatusChip(
                                  status: task.status!,
                                  compact: true,
                                  dense: true,
                                )
                              else
                                Text(task.statusLabel, style: text.dense),
                              if (range != null)
                                Text(
                                  range,
                                  style: text.dense,
                                  semanticsLabel: '任务日期 $range',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _dateRangeLabel(JournalTaskRef task) {
    final DateTime? start = task.startDate;
    final DateTime? end = task.endDate;
    if (start == null && end == null) return null;
    if (start == null) return AppDate.dayShort(end!);
    if (end == null || AppDate.isSameDay(start, end)) {
      return AppDate.dayShort(start);
    }
    return '${AppDate.dayShort(start)} — ${AppDate.dayShort(end)}';
  }

  Widget _buildFooter(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return DecoratedBox(
      key: const Key('journal-task-picker-footer'),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.fieldPage,
          AppSpace.sm,
          AppSpace.fieldPage,
          AppSpace.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('已选 ${_picker.selectedCount} 项', style: text.nav),
                  const SizedBox(height: AppSpace.xxs),
                  Text('确认后带回草稿，随日志一起保存', style: text.dense),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            PaperButton(
              key: const Key('journal-task-picker-confirm'),
              label: '确认引用 (${_picker.selectedCount})',
              onPressed: () => Navigator.of(context).pop(_picker.selection),
            ),
          ],
        ),
      ),
    );
  }
}
