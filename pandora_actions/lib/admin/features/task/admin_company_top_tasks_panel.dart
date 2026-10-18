import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_task_widgets.dart';
import 'company_top_task_config.dart';
import 'company_top_tasks_controller.dart';
import 'task_failures.dart';
import 'task_models.dart';

/// 公司十大任务设置区。
///
/// - 只有管理员与创始人可以修改；其他职位只读并给出原因（不隐藏事实）；
/// - 从**全公司范围**手动勾选最多十条互不重复的任务，勾选跨翻页保留；
/// - 已入选名单用左侧三横线把手拖动排序、右侧圆形叉号移出，逐条有「主页显示」开关；
/// - 确认勾选只更新本地草稿，保存才持久化；保存失败保留修改并提示未保存；
/// - 已关闭任务在显示开关开启时保留；已删除/无权查看的条目从主页展示跳过，
///   后续条目整体前移、不留空位、不自动补位（预览区如实呈现）。
class AdminCompanyTopTasksPanel extends StatefulWidget {
  const AdminCompanyTopTasksPanel({
    super.key,
    required this.controller,
    required this.viewerId,
    this.isVisible = true,
  });

  final CompanyTopTasksController controller;
  final String? viewerId;
  final bool isVisible;

  @override
  State<AdminCompanyTopTasksPanel> createState() =>
      _AdminCompanyTopTasksPanelState();
}

class _AdminCompanyTopTasksPanelState extends State<AdminCompanyTopTasksPanel> {
  final TextEditingController _candidateSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(widget.controller.load());
      // 只读职位不展示候选选择区，也就不发起候选请求。
      if (!widget.controller.readOnly) {
        unawaited(widget.controller.loadCandidates());
      }
    });
  }

  @override
  void dispose() {
    _candidateSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CompanyTopTasksController controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        if (controller.phase == AsyncPhase.loading &&
            controller.saved == null) {
          return const AsyncRegion(
            phase: AsyncPhase.loading,
            loadingLabel: '正在读取公司十大任务配置',
          );
        }
        if (controller.phase == AsyncPhase.failed && controller.saved == null) {
          return AsyncRegion(
            phase: AsyncPhase.failed,
            errorTitle: taskErrorTitle(controller.errorObject),
            errorMessage: controller.errorMessage,
            onRetry: () {
              unawaited(controller.load());
            },
            minHeight: 240,
          );
        }
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PaperSectionTitle(
                '公司十大任务',
                subtitle: '为员工端主页设置：全公司范围手动选择最多十条，指定展示顺序与逐条显示开关',
                trailing: Text(
                  '${controller.draft.length}/${CompanyTopTaskConfig.maxEntries}',
                  style: AppTheme.text(context).dense,
                ),
              ),
              if (controller.readOnlyReason != null)
                AdminNotice.info(controller.readOnlyReason!),
              if (controller.errorMessage != null)
                AdminNotice.error(controller.errorMessage!),
              if (controller.message != null) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                AdminNotice.info(controller.message!),
              ],
              const SizedBox(height: AppSpace.sm),
              if (!controller.readOnly) ...<Widget>[
                // 编辑区优先：先看到已选名单与排序/显示开关，再核对主页效果，
                // 最后进入候选列表。只读职位仍先看到完整预览与只读说明。
                _selectedList(context),
                const SizedBox(height: AppSpace.md),
                _displayPreview(context),
                const SizedBox(height: AppSpace.md),
                _candidateList(context),
              ] else ...<Widget>[
                _displayPreview(context),
                const SizedBox(height: AppSpace.sm),
                Text(
                  '当前职位只能查看该配置；修改只允许管理员与创始人。',
                  style: AppTheme.text(context).dense,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _displayPreview(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final CompanyTopTasksController controller = widget.controller;
    final List<TaskView> displayed = controller.displayedTasks;
    final List<String> unavailable = controller.unavailableTaskIds;

    // 预览是只读核对区，不应先把首屏占满；给内部列表一个稳定的可视高度，
    // 多出的条目在预览卡内滚动。已选名单（真正的编辑区）因此能进入首屏，
    // 同时不隐藏任何预览条目、不改动业务数据。
    const double previewListMaxHeight = AppSpace.xl * 5;

    final List<Widget> previewRows = <Widget>[
      for (int i = 0; i < displayed.length; i += 1)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xxs),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: AppSpace.lg,
                child: Text('${i + 1}.', style: text.dense),
              ),
              Expanded(
                child: AdminFullText(
                  displayed[i].name,
                  style: text.body,
                  semanticLabel: displayed[i].name,
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              Text(
                '${taskSourceText(displayed[i], widget.viewerId)} · ',
                style: text.dense,
              ),
              TaskStatusChip(status: displayed[i].status, dense: true),
            ],
          ),
        ),
    ];

    return PaperCard(
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PaperSectionTitle(
            '主页展示预览',
            subtitle: '关闭显示、已删除或无权查看的条目会被跳过；后续条目整体前移，不自动补位',
          ),
          if (displayed.isEmpty)
            Text('当前没有可展示的条目（主页显示为空态，不补入其他任务）。', style: text.dense)
          else
            ConstrainedBox(
              key: const Key('top-preview-scroll'),
              constraints: const BoxConstraints(
                maxHeight: previewListMaxHeight,
              ),
              child: Scrollbar(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: previewRows,
                  ),
                ),
              ),
            ),
          if (unavailable.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpace.xs),
            AdminNotice.info(
              '配置中 ${unavailable.length} 条任务当前不可读取（已逻辑删除或无权查看），'
              '已从主页展示跳过：${unavailable.join('、')}。可用右侧圆形叉号移出配置。',
            ),
          ],
        ],
      ),
    );
  }

  Widget _selectedList(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final CompanyTopTasksController controller = widget.controller;
    final List<CompanyTopTaskEntry> entries = controller.entries;

    final Widget actions = Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      alignment: WrapAlignment.end,
      children: <Widget>[
        AdminActionButton(
          label: controller.isSaving ? '保存中…' : '保存',
          icon: PaperGlyph.save,
          onPressed: () {
            unawaited(controller.save());
          },
          disabledReason: controller.isDirty ? null : '没有需要保存的修改。',
        ),
        AdminActionButton(
          label: '放弃修改',
          onPressed: controller.isDirty ? controller.discardChanges : null,
          disabledReason: controller.isDirty ? null : '没有未保存的修改。',
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // 1024 桌面或 1.3 字号时，320 宽的固定动作列会把「已入选名单」
            // 标题和说明压成两三行；这种宽度下让动作单独成行，标题与说明
            // 使用整行宽度。1366 / 1.0 仍保持标题右侧的动作布局。
            final bool compact = constraints.maxWidth < 900;
            if (!compact) {
              return PaperSectionTitle(
                '已入选名单（顺序 = 主页展示顺序）',
                subtitle: '左侧把手拖动排序，右侧圆形叉号移出；移出后不自动补位',
                trailing: SizedBox(width: 320, child: actions),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const PaperSectionTitle(
                  '已入选名单（顺序 = 主页展示顺序）',
                  subtitle: '左侧把手拖动排序，右侧圆形叉号移出；移出后不自动补位',
                ),
                Align(alignment: Alignment.centerRight, child: actions),
                const SizedBox(height: AppSpace.xs),
              ],
            );
          },
        ),
        if (entries.isEmpty)
          Text('名单为空：从下方候选列表勾选并按「确认选择」加入。', style: text.dense)
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: entries.length,
            // `onReorderItem`：newIndex 已经是移除旧位置后的最终下标，控制器不再自行减一。
            onReorderItem: (int oldIndex, int newIndex) {
              controller.moveEntry(oldIndex, newIndex);
            },
            itemBuilder: (BuildContext context, int index) {
              final CompanyTopTaskEntry entry = entries[index];
              final TaskView? task = controller.taskOf(entry.taskId);
              final String name = task?.name ?? entry.taskId;
              return Padding(
                key: ValueKey<String>('top-entry-${entry.taskId}'),
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: PaperCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.xs,
                    vertical: AppSpace.xxs,
                  ),
                  child: Row(
                    children: <Widget>[
                      ReorderableDragStartListener(
                        index: index,
                        child: ReorderHandle(
                          index: index,
                          semanticLabel: '拖动排序：$name',
                        ),
                      ),
                      SizedBox(
                        width: AppSpace.lg,
                        child: Text('${index + 1}.', style: text.dense),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            AdminFullText(
                              name,
                              style: text.body,
                              semanticLabel: name,
                            ),
                            if (task == null)
                              Text(
                                '该任务当前不可读取（已逻辑删除或无权查看）：保存后不会出现在主页展示中。',
                                style: text.dense,
                              )
                            else
                              AdminFullText(
                                '${taskSourceText(task, widget.viewerId)} · '
                                '创建者 ${task.creatorName} · ${task.status.label}',
                                style: text.dense,
                                semanticLabel: '${task.name}：来源、创建者与状态',
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.xs),
                      SizedBox(
                        width: 168,
                        child: PaperCheckboxField(
                          value: entry.visible,
                          label: '主页显示',
                          onChanged: (bool? _) {
                            controller.toggleEntryVisibility(entry.taskId);
                          },
                        ),
                      ),
                      PaperIconButton(
                        glyph: PaperGlyph.remove,
                        semanticLabel: '从公司十大任务移出：$name',
                        tooltip: '从公司十大任务移出',
                        onPressed: () {
                          controller.removeEntry(entry.taskId);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _candidateList(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final CompanyTopTasksController controller = widget.controller;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperSectionTitle(
          '全公司任务候选（手动勾选，最多十条且互不重复）',
          subtitle: '勾选跨翻页保留；确认选择只写入本地草稿，保存后才持久化',
          trailing: Text(
            '已勾选 ${controller.selectedCount}/${CompanyTopTaskConfig.maxEntries}',
            style: text.dense,
          ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: PaperTextField(
                label: '搜索公司任务',
                hintText: '任务名称 / 详情 / 创建者',
                controller: _candidateSearch,
                textInputAction: TextInputAction.search,
                onFieldSubmitted: controller.setCandidateKeyword,
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            AdminActionButton(
              label: '查询',
              icon: PaperGlyph.search,
              onPressed: () =>
                  controller.setCandidateKeyword(_candidateSearch.text),
            ),
            const SizedBox(width: AppSpace.xs),
            AdminActionButton(
              label: '确认选择',
              icon: PaperGlyph.check,
              onPressed: () {
                controller.applySelection();
              },
              disabledReason: controller.selectionDiffers
                  ? null
                  : '勾选结果与名单当前内容一致。',
            ),
            const SizedBox(width: AppSpace.xs),
            AdminActionButton(
              label: '放弃勾选',
              onPressed: controller.selectionDiffers
                  ? controller.resetSelection
                  : null,
              disabledReason: controller.selectionDiffers
                  ? null
                  : '没有待确认的勾选变化。',
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        SizedBox(
          height: 320,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.fieldBorder,
              border: Border.all(
                color: AppTheme.colors(context).hairline,
                width: AppStroke.hair,
              ),
            ),
            child: _candidateBody(context),
          ),
        ),
      ],
    );
  }

  Widget _candidateBody(BuildContext context) {
    final CompanyTopTasksController controller = widget.controller;

    if (controller.candidatesError != null && controller.candidates.isEmpty) {
      return AsyncRegion(
        phase: AsyncPhase.failed,
        errorTitle: taskErrorTitle(controller.candidatesError),
        errorMessage: describeTaskError(controller.candidatesError),
        onRetry: () {
          unawaited(controller.retryCandidates());
        },
        minHeight: 200,
      );
    }
    if (controller.candidatesInitialLoading) {
      return const AsyncRegion(
        phase: AsyncPhase.loading,
        loadingLabel: '正在读取公司任务',
        minHeight: 200,
      );
    }
    if (controller.candidates.isEmpty) {
      return AsyncRegion(
        phase: AsyncPhase.empty,
        emptyTitle: '没有匹配的公司任务',
        emptyMessage: '换一个关键字，或先在上方创建任务。',
        minHeight: 200,
      );
    }
    return PagedListView<TaskView>(
      controller: controller.candidatesController,
      isVisible: widget.isVisible,
      padding: const EdgeInsets.all(AppSpace.xs),
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: AppSpace.xs),
      footer: PaperListFooter(
        isLoading:
            controller.candidatesLoading &&
            !controller.candidatesInitialLoading,
        error: controller.candidatesError == null
            ? null
            : describeTaskError(controller.candidatesError),
        hasMore: controller.candidatesHasMore,
        onRetry: () {
          unawaited(controller.retryCandidates());
        },
      ),
      itemBuilder: (BuildContext context, TaskView task, int index) {
        final CompanyTopTaskEntry? entry = controller.entryOf(task.id);
        final String inList = entry == null
            ? ''
            : (entry.visible ? ' · 已在名单中（主页显示）' : ' · 已在名单中（主页不显示）');
        return PaperCheckboxField(
          key: ValueKey<String>('candidate-${task.id}'),
          value: controller.isCandidateSelected(task.id),
          label: task.name,
          description:
              '${taskSourceText(task, widget.viewerId)} · 创建者 ${task.creatorName} · '
              '${task.status.label} · ${taskEndText(task)}$inList',
          onChanged: (bool? _) {
            controller.toggleCandidate(task.id);
          },
        );
      },
    );
  }
}
