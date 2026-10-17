import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import '../domain/journal_day.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import '../state/journal_read_controller.dart';
import 'journal_status_banner.dart';

/// 日志只读全文（`/journal/history/:id`）。
///
/// 规格「当天编辑与历史阅读分区」：历史列表进入全文、首页日志摘要复用同一视图；
/// **当天日志在此同样只读**，本页没有任何保存、修改或重写动作。
/// 返回时回到进入前的来源页面（首页/历史列表），不会覆盖日志编辑区的未保存内容。
class JournalReadPage extends StatefulWidget {
  const JournalReadPage({
    super.key,
    required this.journalId,
    this.repository,
    this.navigator,
    this.clock,
  });

  /// 与 `JournalDetailPage({required String id})` 等价的命名构造。
  const JournalReadPage.of({
    super.key,
    required String id,
    this.repository,
    this.navigator,
    this.clock,
  }) : journalId = id;

  /// 目标日志标识。
  final String journalId;

  /// 日志数据端口；null 时取 [JournalRepositoryScope]，都没有则显式失败。
  final JournalRepository? repository;

  /// 导航出口；null 时使用 go_router 真实路由。
  final JournalNavigator? navigator;

  /// 时钟（判断「是不是今天的日志」只影响提示文案）。
  final JournalClock? clock;

  @override
  State<JournalReadPage> createState() => _JournalReadPageState();
}

class _JournalReadPageState extends State<JournalReadPage> {
  late final JournalNavigator _navigator =
      widget.navigator ?? const RouteJournalNavigator();
  late final JournalClock _clock = widget.clock ?? const SystemJournalClock();

  JournalRepository? _repository;
  JournalReadController? _read;
  String? _journalId;
  bool _visible = true;
  bool _started = false;
  bool _needsReload = false;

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
          key: const Key('journal-read-frame'),
          header: PageHeader(
            // 阅读对象的上下文（具体日期），不是「日志详情」这类页面类型标题。
            contextLabel: entry == null
                ? null
                : AppDate.day(entry.businessDate),
            showBack: true,
            onBack: () => _navigator.back(context),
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

  Widget _buildEntry(BuildContext context, JournalEntry entry) {
    return ListView(
      key: const Key('journal-read-body'),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        if (entry.isSameBusinessDate(
          JournalBusinessDay.businessDateOf(_clock.now()),
        )) ...<Widget>[
          const JournalStatusBanner(
            message: '这是今天的日志，本视图与历史一样只读；修改请回到日志页的当天编辑区。',
            tone: JournalBannerTone.info,
          ),
          const SizedBox(height: AppSpace.md),
        ],
        _ReadTextSection(title: '当天工作', body: entry.workedText),
        const SizedBox(height: AppSpace.md),
        _ReadTextSection(title: '后续计划', body: entry.planText),
        if (entry.references.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpace.md),
          const PaperSectionTitle('引用任务'),
          ...entry.references.map(
            (JournalTaskRef reference) => _ReadReferenceRow(
              reference: reference,
              onOpenTask: () =>
                  _navigator.openTaskDetail(context, reference.taskId),
            ),
          ),
        ],
        if (entry.hasReportFailure) ...<Widget>[
          const SizedBox(height: AppSpace.md),
          JournalStatusBanner(
            tone: JournalBannerTone.warning,
            glyph: PaperGlyph.ai,
            message:
                'AI 报告暂时无法生成：'
                '${entry.reportMessage ?? '未提供失败说明'}。'
                '日志原文已保存，本页可继续只读查看。',
          ),
        ],
      ],
    );
  }
}

class _ReadTextSection extends StatelessWidget {
  const _ReadTextSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperSectionTitle(title),
        ReadOnlyText(
          // 原文不 trim：空白也是用户输入的一部分，只按「字符是否为空」决定是否提示。
          body.isEmpty ? '（这部分原文为空）' : body,
          style: text.body,
        ),
      ],
    );
  }
}

class _ReadReferenceRow extends StatelessWidget {
  const _ReadReferenceRow({required this.reference, this.onOpenTask});

  final JournalTaskRef reference;
  final VoidCallback? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenTask,
        child: Row(
          children: <Widget>[
            Expanded(
              child: OverflowText(
                reference.title,
                style: text.body,
                semanticsLabel: '引用任务 ${reference.title}',
              ),
            ),
            const SizedBox(width: AppSpace.xs),
            if (reference.status != null)
              TaskStatusChip(status: reference.status!)
            else
              Text(reference.statusLabel, style: text.dense),
          ],
        ),
      ),
    );
  }
}

/// 与 `frontend--field-navigation` 已锁定签名一致的日志全文入口。
///
/// 其 contract §3.3 写的是 `JournalDetailPage({required String id, FieldRepository? repository})`；
/// 本类是该签名的薄封装，实现与只读语义完全由 [JournalReadPage] 提供，不复制视图。
class JournalDetailPage extends StatelessWidget {
  const JournalDetailPage({
    super.key,
    required this.id,
    this.repository,
    this.navigator,
    this.clock,
  });

  /// 目标日志标识。
  final String id;

  /// 日志数据端口（与日志页、历史列表共享同一实例）。
  final JournalRepository? repository;

  /// 导航出口。
  final JournalNavigator? navigator;

  /// 时钟。
  final JournalClock? clock;

  @override
  Widget build(BuildContext context) => JournalReadPage(
    journalId: id,
    repository: repository,
    navigator: navigator,
    clock: clock,
  );
}
