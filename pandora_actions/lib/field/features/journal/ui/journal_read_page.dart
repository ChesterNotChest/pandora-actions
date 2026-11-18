import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/session_bound_route.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../domain/journal_day.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import '../state/journal_read_controller.dart';
import 'journal_read_widgets.dart';
import '../../annotations/annotation_repository.dart';
import '../../annotations/annotation_sections.dart';

/// 日志全文（`/journal/history/:id`）。
///
/// 历史列表进入全文、首页日志摘要复用同一视图；只有本人的**今天**日志可修改，
/// D-1/D-2 及更早历史（包括刚补写成功的日志）与他人日志只读。
/// 返回时回到进入前的来源页面（首页/历史列表），不会覆盖日志编辑区的未保存内容。
class JournalReadPage extends StatefulWidget {
  const JournalReadPage({
    super.key,
    required this.journalId,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.pageTitle,
    this.annotationRepository,
    this.forceReadOnly = false,
    this.focusCommentId,
    this.notificationNotice,
    this.onBack,
  });

  /// 与 `JournalDetailPage({required String id})` 等价的命名构造。
  const JournalReadPage.of({
    super.key,
    required String id,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.pageTitle,
    this.annotationRepository,
    this.forceReadOnly = false,
    this.focusCommentId,
    this.notificationNotice,
    this.onBack,
  }) : journalId = id;

  /// 目标日志标识。
  final String journalId;
  final String? pageTitle;

  /// 日志数据端口；null 时取 [JournalRepositoryScope]，都没有则显式失败。
  final JournalRepository? repository;

  /// 评论/标签附属端口；省略时从运行时数据源解析。
  final AnnotationRepository? annotationRepository;
  final bool forceReadOnly;
  final int? focusCommentId;
  final Widget? notificationNotice;
  final VoidCallback? onBack;

  /// 导航出口；null 时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  /// 业务时钟，传给阅读控制器。
  final JournalClock? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  @override
  State<JournalReadPage> createState() => _JournalReadPageState();
}

class _JournalReadPageState extends State<JournalReadPage> {
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();
  late final JournalClock _clock = widget.clock ?? const SystemJournalClock();
  late final BusinessTime _businessTime =
      widget.businessTime ?? BusinessTime.fromEnvironment();

  DateTime get _today =>
      JournalBusinessDay.businessDateOf(_clock.now(), time: _businessTime);

  /// 本人日志在创建后的编辑窗口内显示正文和普通标签编辑入口。
  bool _canEditEntry(JournalEntry entry) =>
      !widget.forceReadOnly &&
      entry.isOwn &&
      (entry.createdAt == null
          ? JournalBusinessDay.isToday(entry.businessDate, _today)
          : entry.editableAt(_clock.now())) &&
      _repository is JournalDateRepository;

  AnnotationRepository? get _annotations =>
      widget.annotationRepository ??
      FieldPageDependencies.of(context).dataSources?.annotationRepository;

  JournalRepository? _repository;
  JournalReadController? _read;
  String? _journalId;
  bool _visible = true;
  bool _started = false;
  bool _needsReload = false;
  bool _openingEditor = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final JournalRepository repository =
        widget.repository ??
        JournalRepositoryScope.maybeOf(context) ??
        const UnavailableJournalRepository();
    if (!identical(repository, _repository) ||
        _read == null ||
        _journalId != widget.journalId) {
      _repository = repository;
      _journalId = widget.journalId;
      _read?.dispose();
      _read = JournalReadController(
        repository: repository,
        journalId: widget.journalId,
        clock: _clock,
        businessTime: _businessTime,
      );
      _started = false;
    }

    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    if (!visible && _visible && _started) {
      // 离开可见范围：作废在途读取，不留常驻加载态。
      _read?.cancelPending('hidden');
      _needsReload = true;
    }
    _visible = visible;
    if (visible && !_started) {
      _started = true;
      scheduleMicrotask(() => _read?.load());
    } else if (visible && _needsReload) {
      // 返回可见范围：重新读取这条日志（只读，不写任何内容）。
      _needsReload = false;
      scheduleMicrotask(() => _read?.load(force: true));
    }
  }

  @override
  void dispose() {
    _read?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final JournalReadController read = _read!;
    return ListenableBuilder(
      listenable: read,
      builder: (BuildContext context, Widget? child) {
        final JournalEntry? entry = read.entry;
        return FieldPageFrame(
          artMotif: CheerfulMotif.journal,
          key: const Key('journal-read-frame'),
          header: PageHeader(
            // 阅读对象的上下文（具体日期），不是「日志详情」这类页面类型标题。
            contextLabel:
                widget.pageTitle ??
                (entry == null ? null : AppDate.day(entry.businessDate)),
            showBack: true,
            onBack: widget.onBack ?? () => _navigator.back(context),
          ),
          isVisible: _visible,
          onRefresh: () => read.refresh(),
          child: _buildBody(context, read),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, JournalReadController read) {
    if (!_visible && read.phase == JournalReadPhase.loading) {
      // 不在可见范围且还没有数据：不请求，也不呈现加载态。
      return const SizedBox.shrink();
    }
    final JournalEntry? entry = read.entry;
    return AsyncRegion(
      phase: _asyncPhase(read),
      errorTitle: read.phase == JournalReadPhase.notFound ? '日志不存在' : '读取失败',
      errorMessage: read.failureMessage,
      deniedMessage: read.failureMessage ?? '当前账号没有查看这条日志的权限。',
      onRetry: () => read.load(force: true),
      child: entry == null
          ? const SizedBox.shrink()
          : _buildEntry(context, entry),
    );
  }

  AsyncPhase _asyncPhase(JournalReadController read) {
    switch (read.phase) {
      case JournalReadPhase.loading:
        return AsyncPhase.loading;
      case JournalReadPhase.ready:
        return AsyncPhase.ready;
      case JournalReadPhase.notFound:
        return AsyncPhase.failed;
      case JournalReadPhase.denied:
        return AsyncPhase.denied;
      case JournalReadPhase.failed:
        return AsyncPhase.failed;
    }
  }

  /// 从全文进入**同一个完整按日编辑页**（与日志入口直接进入的旧编辑器一致）。
  ///
  /// 全文页不再内联编辑卡片；编辑/补写、初始标签、草稿、保存和确认都不变。
  Future<void> _openEditor(JournalEntry entry) async {
    if (_openingEditor || !_canEditEntry(entry)) return;
    final JournalRepository? repository = _repository;
    if (repository is! JournalDateRepository) return;
    _openingEditor = true;
    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    final AuthSessionController? session = dependencies.sessionController;
    try {
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) {
            final page = JournalEditorPage(
              repository: repository,
              navigator: _navigator,
              clock: _clock,
              businessTime: _businessTime,
              businessDate: entry.businessDate,
              annotationRepository: _annotations,
            );
            final Widget content = session == null
                ? page
                : SessionGate(controller: session, child: page);
            return FieldPageDependenciesScope(
              dependencies: dependencies,
              child: session == null
                  ? content
                  : SessionBoundRoute(controller: session, child: content),
            );
          },
        ),
      );
    } finally {
      _openingEditor = false;
    }
    if (mounted) await _read?.refresh();
  }

  Widget _buildEntry(BuildContext context, JournalEntry entry) {
    final children = <Widget>[
      if (widget.notificationNotice != null) widget.notificationNotice!,
      if (_canEditEntry(entry))
        TextButton(
          key: const Key('journal-read-edit-button'),
          onPressed: _openingEditor ? null : () => _openEditor(entry),
          child: const Text('修改日志'),
        ),
      JournalReadBodyCard(body: entry.body),
      if (int.tryParse(entry.id) case final int id) ...<Widget>[
        TargetTagSection(
          key: ValueKey('journal-tags-$id'),
          refreshToken: entry,
          type: AnnotationTarget.journal,
          targetId: id,
          repository: _annotations,
          allowEditing: _canEditEntry(entry),
        ),
        CommentSection(
          key: ValueKey('journal-comments-$id'),
          focusCommentId: widget.focusCommentId,
          refreshToken: entry,
          type: AnnotationTarget.journal,
          targetId: id,
          repository: _annotations,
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
    ];
    if (widget.focusCommentId != null) {
      return SingleChildScrollView(
        key: const Key('journal-read-body'),
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }
    return ListView(
      key: const Key('journal-read-body'),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: children,
    );
  }
}

/// 与 `frontend--field-navigation` 已锁定签名一致的日志全文入口。
///
/// 其 contract §3.3 写的是 `JournalDetailPage({required String id, FieldRepository? repository})`；
/// 本类是该签名的薄封装，实现与读取/修改语义完全由 [JournalReadPage] 提供，不复制视图。
class JournalDetailPage extends StatelessWidget {
  const JournalDetailPage({
    super.key,
    required this.id,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
    this.annotationRepository,
  });

  /// 目标日志标识。
  final String id;

  /// 日志数据端口（与日志页、历史列表共享同一实例）。
  final JournalRepository? repository;

  /// 导航出口。
  final JournalNavigator? navigator;

  /// 时钟。
  final JournalClock? clock;

  /// 业务时区；省略时读取构建配置。
  final BusinessTime? businessTime;

  /// 评论/标签附属端口。
  final AnnotationRepository? annotationRepository;

  @override
  Widget build(BuildContext context) => JournalReadPage(
    journalId: id,
    repository: repository,
    navigator: navigator,
    clock: clock,
    businessTime: businessTime,
    annotationRepository: annotationRepository,
  );
}
