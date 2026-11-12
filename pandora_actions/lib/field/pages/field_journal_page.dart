import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../features/annotations/annotation_repository.dart';
import '../features/annotations/annotation_sections.dart';
import '../features/journal/ui/journal_calendar_page.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_draft_scope.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/journal_repository_scope.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_date_bar.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_editor_card.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_initial_tags_section.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_widgets.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_reference_section.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_status_banner.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

/// 日志入口：默认显示月历，指定业务日期时进入已有按日编辑器。
class FieldJournalPage extends StatelessWidget {
  const FieldJournalPage({
    super.key,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.draftStore,
    this.businessDate,
    this.annotationRepository,
  });
  final JournalRepository? repository;
  final JournalNavigator? navigator;
  final JournalClock? clock;
  final BusinessTime? businessTime;
  final JournalDraftStore? draftStore;
  final DateTime? businessDate;

  /// 初始标签目录读取端口；省略时从运行时数据源解析。
  final AnnotationRepository? annotationRepository;

  Widget _editor(BuildContext context, DateTime date) => JournalEditorPage(
    repository: repository,
    navigator: navigator,
    clock: clock,
    businessTime:
        businessTime ?? FieldPageDependencies.of(context).businessTime,
    draftStore: draftStore,
    businessDate: date,
    annotationRepository: annotationRepository,
  );

  @override
  Widget build(BuildContext context) => businessDate != null
      ? _editor(context, businessDate!)
      : JournalCalendarPage(
          repository: repository,
          navigator: navigator,
          clock: clock,
          businessTime: businessTime,
          editorBuilder: (date) => _editor(context, date),
        );
}

/// 按指定业务日期编辑日志，复用既有读写、引用和草稿规则。
/// 月历页与历史补写入口共用；已保存记录仍保留同一 id。
/// 本页面作为独立编辑页打开，不再承担月历或历史列表导航。
class JournalEditorPage extends StatefulWidget {
  const JournalEditorPage({
    super.key,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.draftStore,
    this.businessDate,
    this.annotationRepository,
  });

  /// 日志读写数据端口（与历史列表、只读全文共享同一实例）。
  final JournalRepository? repository;

  /// 导航出口；省略时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  /// 业务日时钟；省略时使用系统时钟。
  final JournalClock? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  /// 本机草稿保存点；省略时取 [JournalDraftScope]，都没有则用进程内实现，
  /// 使未保存草稿能在页面被路由销毁重建后恢复（SPEC：从历史列表返回保留草稿）。
  final JournalDraftStore? draftStore;
  final DateTime? businessDate;

  /// 初始标签目录读取端口；省略时从运行时数据源解析。
  final AnnotationRepository? annotationRepository;

  @override
  State<JournalEditorPage> createState() => _JournalEditorPageState();
}

class _JournalEditorPageState extends State<JournalEditorPage> {
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();
  late final JournalClock _clock = widget.clock ?? const SystemJournalClock();
  late final BusinessTime _businessTime =
      widget.businessTime ?? BusinessTime.fromEnvironment();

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
        dailyPlansRepository: FieldPageDependencies.of(context)
            .dailyPlansRepository,
        clock: _clock,
        businessTime: _businessTime,
        draftStore: draftStore,
        draftScopeKey: draftScopeKey,
        targetDate: widget.businessDate,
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
      // 页眉只放当天日期的业务上下文；正文不重复日期。「个人十大任务」的
      // 入口在**视图页眉**（`frontend--field-navigation`），日志页不再提供
      // 翻转动作。月历首页的创建日志动作由 JournalCalendarPage 负责；
      // 人员查找只在视图页眉提供，本编辑页没有下级快捷入口。
      header: PageHeader(
        key: const Key('journal-page-header'),
        showBack: widget.businessDate != null,
        // 补写编辑器由历史列表以原生路由压在本栏之上，`pop()` 在无栈可弹时
        // 会断言失败；`maybePop` 让返回键在任一路径下都只是「尝试返回」。
        onBack: widget.businessDate == null
            ? null
            : () => Navigator.of(context).maybePop(),
        contextWidget: _JournalHeaderDate(editor: editor),
      ),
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
    if (editor.isReadOnly) return _buildReadOnlyBody(context, editor);
    final double available =
        constraints.maxHeight.isFinite && constraints.maxHeight > 0
        ? constraints.maxHeight
        : JournalLayout.fallbackExtent;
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
          children: <Widget>[
            if (widget.businessDate != null) ...<Widget>[
              _JournalDaySwitch(editor: editor),
              const SizedBox(height: AppSpace.sm),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[_buildEditingRegion(context, editor)],
            ),
            if (int.tryParse(editor.existingEntry?.id ?? '')
                case final int id) ...<Widget>[
              TargetTagSection(
                key: ValueKey('editor-journal-tags-$id'),
                refreshToken: editor.existingEntry,
                type: AnnotationTarget.journal,
                targetId: id,
                repository: _annotationRepository(context),
                allowEditing: !editor.isReadOnly,
              ),
              const SizedBox(height: AppSpace.md),
              CommentSection(
                key: ValueKey('editor-journal-comments-$id'),
                refreshToken: editor.existingEntry,
                type: AnnotationTarget.journal,
                targetId: id,
                repository: _annotationRepository(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  AnnotationRepository? _annotationRepository(BuildContext context) =>
      widget.annotationRepository ??
      FieldPageDependencies.of(context).dataSources?.annotationRepository;

  /// 历史已有（含刚刚补写成功）日志的只读全文。
  ///
  /// 不渲染编辑卡、保存/取消、引用选择、初始标签选择或普通标签增删入口；
  /// 评论仍按查看资格独立开放，标签由服务端返回既有关系，只读展示。
  Widget _buildReadOnlyBody(
    BuildContext context,
    JournalEditorController editor,
  ) {
    final JournalEntry entry = editor.existingEntry!;
    return ListView(
      key: const Key('journal-readonly-body'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xs,
        AppSpace.fieldPage,
        AppSpace.md,
      ),
      children: <Widget>[
        if (widget.businessDate != null) ...<Widget>[
          _JournalDaySwitch(editor: editor),
          const SizedBox(height: AppSpace.sm),
        ],
        if (editor.statusMessage != null) ...<Widget>[
          JournalStatusBanner(
            message: editor.statusMessage!,
            tone: editor.lastSubmitStatus == JournalSubmitStatus.saved
                ? JournalBannerTone.success
                : JournalBannerTone.info,
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        JournalReadBodyCard(body: entry.body),
        if (int.tryParse(entry.id) case final int id) ...<Widget>[
          TargetTagSection(
            key: ValueKey('editor-journal-tags-$id'),
            refreshToken: entry,
            type: AnnotationTarget.journal,
            targetId: id,
            repository: _annotationRepository(context),
            allowEditing: false,
          ),
          CommentSection(
            key: ValueKey('editor-journal-comments-$id'),
            refreshToken: entry,
            type: AnnotationTarget.journal,
            targetId: id,
            repository: _annotationRepository(context),
          ),
        ],
        if (entry.references.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpace.md),
          const PaperSectionTitle('引用任务'),
          ...entry.references.map(
            (JournalTaskRef reference) => JournalReadReferenceRow(
              reference: reference,
              onOpenTask: () =>
                  _navigator.openTaskDetail(context, reference.taskId),
            ),
          ),
        ],
        if (entry.hasReportFailure) ...<Widget>[
          const SizedBox(height: AppSpace.md),
          JournalReadReportBanner(entry: entry),
        ],
      ],
    );
  }

  /// 正文完整展开，卡外引用区沿用既有按日编辑限制。
  Widget _buildEditingRegion(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          KeyedSubtree(
            key: const Key('journal-editor-area'),
            child: JournalEditorCard(
              controller: editor,
              onLoadToday: editor.openedAsToday
                  ? () => _confirmLoadToday(context, editor)
                  : null,
              onSave: () => _saveWithBackfillConfirmation(context, editor),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          if (!editor.canEditReferences)
            Column(
              children: [
                for (final ref in editor.draft.references)
                  TextButton(
                    onPressed: () =>
                        _navigator.openTaskDetail(context, ref.taskId),
                    child: Text(ref.title),
                  ),
              ],
            )
          else
            JournalReferenceSection(
              references: editor.draft.references,
              onRemove: editor.removeReference,
              onOpenTask: (String taskId) =>
                  _navigator.openTaskDetail(context, taskId),
              onPick: () => _pickReferences(context, editor),
            ),
          if (editor.canChooseInitialTags) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            JournalInitialTagsSection(
              controller: editor,
              repository: _annotationRepository(context),
            ),
          ],
        ],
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
    final List<JournalTaskRef>? selection = await JournalTaskPickerPage.show(
      context,
      repository: _resolvedRepository,
      initiallySelected: editor.draft.references,
    );
    if (selection == null) return;
    editor.setReferences(selection);
  }

  /// 历史缺失日期提交前必须明确确认“补写成功后不可再编辑”。
  ///
  /// 取消不写入，草稿与入口保持原样；今天编辑/已有更新不需要此确认。
  Future<void> _saveWithBackfillConfirmation(
    BuildContext context,
    JournalEditorController editor,
  ) async {
    if (editor.isBackfill && editor.canBackfill) {
      final bool confirmed = await showPaperConfirmDialog(
        context,
        title: '确认补写历史日志？',
        message: '将为该日期新建一条日志，保存后 24 小时内仍可编辑。',
        confirmLabel: '确认补写',
      );
      if (!confirmed || !mounted) return;
      await editor.submit(backfillConfirmed: true);
      return;
    }
    await editor.submit();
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

/// 页眉中的当天日期：只订阅编辑器而不重建整个页面框架。
///
/// 日期随 `openBusinessDate` 更新；正文、下拉刷新与页面保活状态不因日期
/// 变化而重置。日期仍是界面上唯一的当天日期，不与正文重复。
class _JournalHeaderDate extends StatelessWidget {
  const _JournalHeaderDate({required this.editor});

  final JournalEditorController editor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: editor,
      builder: (BuildContext context, Widget? child) => JournalDateBar(
        key: const Key('journal-header-date'),
        businessDate: editor.openBusinessDate,
      ),
    );
  }
}

/// 编辑器内的三日切换：今天、昨天、前天。
///
/// 点击只切换目标业务日并重新读取该日日志；已有日志能否编辑由「新建后 24 小时」
/// 窗口决定，与日期是否是今天无关。切换期间（保存中）不可点击。
class _JournalDaySwitch extends StatelessWidget {
  const _JournalDaySwitch({required this.editor});

  final JournalEditorController editor;

  static const List<String> _labels = <String>['今天', '昨天', '前天'];
  static const List<String> _keys = <String>[
    'today',
    'yesterday',
    'before-yesterday',
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: editor,
      builder: (BuildContext context, Widget? child) {
        final AppColors colors = AppTheme.colors(context);
        final AppTextStyles text = AppTheme.text(context);
        final DateTime today = editor.currentBusinessDate;
        final DateTime current = editor.openBusinessDate;
        const double gap = 6;
        return Row(
          key: const Key('journal-day-switch'),
          children: <Widget>[
            for (int index = 0; index < _labels.length; index++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: index == _labels.length - 1 ? 0 : gap,
                  ),
                  child: _tab(
                    context: context,
                    colors: colors,
                    text: text,
                    index: index,
                    selected: JournalBusinessDay.isSameDay(
                      current,
                      today.subtract(Duration(days: index)),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tab({
    required BuildContext context,
    required AppColors colors,
    required AppTextStyles text,
    required int index,
    required bool selected,
  }) {
    final bool enabled = !editor.isSubmitting;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: Key('journal-day-tab-${_keys[index]}'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () => editor.switchToDate(
                editor.currentBusinessDate.subtract(Duration(days: index)),
              )
            : null,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colors.paper : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected
                  ? colors.ink
                  : colors.inkMuted.withValues(alpha: 0.32),
            ),
          ),
          child: Text(
            _labels[index],
            style: text.dense.copyWith(
              color: enabled ? colors.ink : colors.inkMuted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
