import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_draft_scope.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/journal_repository_scope.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_date_bar.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_editor_card.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_sheet.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

/// 员工端日志主页面（底部入口 3 的日志面，路由 `/journal`）。
///
/// 规格 `frontend--field-journal`：
/// * 主页面**只**承载当天日志编辑区（首屏约占可用内容高度的 70%）与首屏底部的
///   「历史日志 · 查看全部」入口，不嵌入历史摘要列表、不混入任务列表；
/// * 每人每天一条：进入时读取当天已有日志，保存更新同一条；
/// * 支持手动引用任务（引用不依赖 AI 拆解）；
/// * 历史列表与只读全文是**独立子路由**（`/journal/history`、`/journal/history/:id`），
///   未进入不预取；本页不新增底部顶层入口。
///
/// 依赖注入：`repository` 省略时取 [JournalRepositoryScope]，都没有则使用
/// [UnavailableJournalRepository] —— **显式失败**，不用示例数据或空结果伪装成功。
class FieldJournalPage extends StatefulWidget {
  const FieldJournalPage({
    super.key,
    this.repository,
    this.navigator,
    this.clock,
    this.draftStore,
  });

  /// 日志读写数据端口（与历史列表、只读全文共享同一实例）。
  final JournalRepository? repository;

  /// 导航出口；省略时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  /// 业务日时钟（东八区）；省略时使用系统时钟。
  final JournalClock? clock;

  /// 本机草稿保存点；省略时取 [JournalDraftScope]，都没有则用进程内实现，
  /// 使未保存草稿能在页面被路由销毁重建后恢复（SPEC：从历史列表返回保留草稿）。
  final JournalDraftStore? draftStore;

  @override
  State<FieldJournalPage> createState() => _FieldJournalPageState();
}

class _FieldJournalPageState extends State<FieldJournalPage> {
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();
  late final JournalClock _clock = widget.clock ?? const SystemJournalClock();

  JournalRepository? _repository;
  JournalDraftStore? _draftStore;
  String _draftScopeKey = 'anonymous';
  JournalEditorController? _editor;
  bool _visible = true;
  bool _started = false;
  bool _needsReload = false;

  JournalRepository get _resolvedRepository =>
      _repository ?? const UnavailableJournalRepository();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final JournalRepository repository =
        widget.repository ??
        JournalRepositoryScope.maybeOf(context) ??
        const UnavailableJournalRepository();
    final JournalDraftStore draftStore =
        widget.draftStore ??
        JournalDraftScope.maybeOf(context) ??
        InMemoryJournalDraftStore.shared;
    // 草稿按账号隔离：换账号不会读到上一个账号的未保存内容。
    final String draftScopeKey =
        FieldPageDependencies.of(context).user?.id ?? 'anonymous';
    if (!identical(repository, _repository) ||
        _editor == null ||
        !identical(draftStore, _draftStore) ||
        draftScopeKey != _draftScopeKey) {
      _repository = repository;
      _draftStore = draftStore;
      _draftScopeKey = draftScopeKey;
      _editor?.dispose();
      _editor = JournalEditorController(
        repository: repository,
        clock: _clock,
        draftStore: draftStore,
        draftScopeKey: draftScopeKey,
      );
      _started = false;
    }

    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    if (!visible && _visible && _started) {
      // 离开可见范围：作废在途读取，不留常驻加载态；回来时重新读取（保留草稿）。
      _editor!.cancelPending('hidden');
      _needsReload = true;
    }
    _visible = visible;
    if (visible && !_started) {
      _started = true;
      scheduleMicrotask(() => _editor?.load());
    } else if (visible && _needsReload) {
      // 返回可见范围：重新读取当天日志。已有未保存草稿不被覆盖，读取失败也保留
      // 现有内容并给出提示（不把编辑区换成失败面板）。
      _needsReload = false;
      scheduleMicrotask(() => _editor?.refresh());
    }
  }

  @override
  void dispose() {
    _editor?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JournalEditorController editor = _editor!;
    return FieldPageFrame(
      key: const Key('field-journal-frame'),
      // 页眉不显示栏目名，也不放刷新入口（刷新按下拉手势）；当天日期在正文日期栏。
      header: const PageHeader(),
      isVisible: _visible,
      onRefresh: () => editor.refresh(),
      child: ListenableBuilder(
        listenable: editor,
        builder: (BuildContext context, Widget? child) => LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) =>
              _buildBody(context, editor, constraints),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    JournalEditorController editor,
    BoxConstraints constraints,
  ) {
    final double available =
        constraints.maxHeight.isFinite && constraints.maxHeight > 0
        ? constraints.maxHeight
        : JournalLayout.fallbackExtent;
    final double editorExtent = math.max(
      JournalLayout.minEditorExtent,
      available * JournalLayout.editorViewportFraction,
    );
    // 页面边距属于正文，不能把卡片直接贴在屏幕左右边缘；日期与编辑卡合成
    // 顶部内容组，只用 spaceBetween 把「历史日志」入口收在首屏底部。
    // 之前把日期、卡片、入口三者一起 spaceBetween，多出来的高度被分到日期
    // 与卡片之间，形成截图里那条约 80dp 的顶部空带。
    const EdgeInsets pagePadding = EdgeInsets.fromLTRB(
      AppSpace.fieldPage,
      AppSpace.xs,
      AppSpace.fieldPage,
      AppSpace.md,
    );
    return SingleChildScrollView(
      key: const Key('journal-body'),
      padding: pagePadding,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, available - pagePadding.vertical),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                JournalDateBar(
                  key: const Key('journal-date-bar'),
                  businessDate: editor.openBusinessDate,
                ),
                const SizedBox(height: AppSpace.sm),
                ConstrainedBox(
                  key: const Key('journal-editor-area'),
                  // 70% 是编辑区的**下限**：常规内容由卡片内 spaceBetween
                  // 撑满；引用、提示或字号让内容更高时整页可滚动，不裁切。
                  constraints: BoxConstraints(minHeight: editorExtent),
                  child: _buildEditorRegion(context, editor),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: JournalHistoryEntry(
                key: const Key('journal-history-entry'),
                onTap: () => _navigator.openHistory(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorRegion(
    BuildContext context,
    JournalEditorController editor,
  ) {
    if (!_visible && editor.phase == JournalEditorPhase.loading) {
      // 不在可见范围且还没有数据：不请求，也不呈现加载态。
      return const SizedBox.shrink();
    }
    return AsyncRegion(
      phase: _asyncPhase(editor.phase),
      loadingLabel: '正在读取当天日志',
      errorMessage: editor.failureMessage,
      deniedMessage: editor.failureMessage ?? '当前账号没有查看或写入本人日志的权限。',
      onRetry: () => editor.load(force: true),
      child: JournalEditorCard(
        controller: editor,
        onPickReferences: () => _pickReferences(context, editor),
        onOpenTaskDetail: (String taskId) =>
            _navigator.openTaskDetail(context, taskId),
        onLoadToday: () => _confirmLoadToday(context, editor),
      ),
    );
  }

  AsyncPhase _asyncPhase(JournalEditorPhase phase) {
    switch (phase) {
      case JournalEditorPhase.loading:
        return AsyncPhase.loading;
      case JournalEditorPhase.ready:
      case JournalEditorPhase.dayRolledOver:
        return AsyncPhase.ready;
      case JournalEditorPhase.denied:
        return AsyncPhase.denied;
      case JournalEditorPhase.failed:
        return AsyncPhase.failed;
    }
  }

  /// 手动引用任务：进入选择流程，确认后只更新当天草稿（保存仍由保存动作完成）。
  Future<void> _pickReferences(
    BuildContext context,
    JournalEditorController editor,
  ) async {
    final List<JournalTaskRef>? selection = await JournalTaskPickerSheet.show(
      context,
      repository: _resolvedRepository,
      initiallySelected: editor.draft.references,
    );
    if (selection == null) return;
    editor.setReferences(selection);
  }

  /// 跨业务日界后的恢复：确认后按今天重新读取（旧的未保存内容无法保存）。
  Future<void> _confirmLoadToday(
    BuildContext context,
    JournalEditorController editor,
  ) async {
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '载入今天的日志',
      message:
          '本页打开的是上一天，这段内容已不能作为今天的日志保存。'
          '载入今天会清空当前未保存的编辑内容。',
      confirmLabel: '确认载入今天',
    );
    if (!confirmed) return;
    await editor.startNewBusinessDay();
  }
}
