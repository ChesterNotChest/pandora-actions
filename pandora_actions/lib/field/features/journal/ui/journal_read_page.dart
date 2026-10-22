import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

import '../domain/journal_day.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import '../journal_navigator.dart';
import '../journal_repository_scope.dart';
import '../state/journal_read_controller.dart';
import 'journal_status_banner.dart';
import '../../annotations/annotation_repository.dart';
import '../../annotations/annotation_sections.dart';

/// 日志全文（`/journal/history/:id`）。
///
/// 规格「当天编辑与历史阅读分区」：历史列表进入全文、首页日志摘要复用同一视图；
/// 本人的近三天日志可修改，窗口之外只读。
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
  }) : journalId = id;

  /// 目标日志标识。
  final String journalId;
  final String? pageTitle;

  /// 日志数据端口；null 时取 [JournalRepositoryScope]，都没有则显式失败。
  final JournalRepository? repository;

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

  JournalRepository? _repository;
  JournalReadController? _read;
  String? _journalId;
  bool _editing = false;
  bool _saving = false;
  String? _editMessage;
  final TextEditingController _worked = TextEditingController();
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
    _worked.dispose();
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
            contextLabel:
                widget.pageTitle ??
                (entry == null ? null : AppDate.day(entry.businessDate)),
            showBack: true,
            onBack: () => _navigator.back(context),
          ),
          isVisible: _visible,
          onRefresh: () async {
            if (!_editing) await read.refresh();
          },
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

  Future<void> _save(JournalEntry entry) async {
    if (_saving) return;
    if (!JournalBusinessDay.isEditable(
      entry.businessDate,
      JournalBusinessDay.businessDateOf(
        _clock.now(),
        time: widget.businessTime,
      ),
    )) {
      setState(() {
        _editMessage = '该日志已超出近三天的修改范围，输入内容已保留。';
      });
      return;
    }
    setState(() {
      _saving = true;
      _editMessage = null;
    });
    try {
      final JournalSaveResult result =
          await (_repository as JournalRewriteRepository).rewriteJournal(
            entry.id,
            entry.toDraft().copyWith(body: _worked.text),
          );
      if (!mounted) return;
      setState(() {
        _editing = false;
        _editMessage = result.reportFailed
            ? '日志已保存；${result.reportMessage ?? "AI 报告暂时无法生成。"}'
            : '日志已保存。';
      });
      await _read!.refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _editMessage = error is JournalFailure ? error.message : '保存失败，请重试。';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Widget _buildEntry(BuildContext context, JournalEntry entry) {
    return ListView(
      key: const Key('journal-read-body'),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        if (!_editing &&
            entry.isOwn &&
            _repository is JournalRewriteRepository &&
            JournalBusinessDay.isEditable(
              entry.businessDate,
              JournalBusinessDay.businessDateOf(
                _clock.now(),
                time: widget.businessTime,
              ),
            ))
          TextButton(
            onPressed: () => setState(() {
              _worked.text = entry.body;
              _editing = true;
              _editMessage = null;
            }),
            child: const Text('修改日志'),
          ),
        if (_editMessage != null)
          JournalStatusBanner(
            message: _editMessage!,
            tone: JournalBannerTone.info,
          ),
        if (_editing) ...<Widget>[
          TextField(
            controller: _worked,
            enabled: !_saving,
            minLines: 3,
            maxLines: null,
            decoration: const InputDecoration(labelText: '日志正文'),
          ),
          TextButton(
            onPressed: _saving ? null : () => _save(entry),
            child: Text(_saving ? '正在保存…' : '保存修改'),
          ),
          TextButton(
            onPressed: _saving
                ? null
                : () => setState(() {
                    _editing = false;
                    _editMessage = null;
                  }),
            child: const Text('取消修改'),
          ),
        ] else
          _ReadBodyCard(body: entry.body),
        if (int.tryParse(entry.id) case final int id) ...<Widget>[
          TargetTagSection(
            key: ValueKey('journal-tags-$id'),
            refreshToken: entry,
            type: AnnotationTarget.journal,
            targetId: id,
          ),
          CommentSection(
            key: ValueKey('journal-comments-$id'),
            refreshToken: entry,
            type: AnnotationTarget.journal,
            targetId: id,
          ),
        ],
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
                '日志原文已保存。',
          ),
        ],
      ],
    );
  }
}

class _ReadBodyCard extends StatelessWidget {
  const _ReadBodyCard({required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return PaperCard(
      key: const Key('journal-read-body-card'),
      hairline: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('正文', style: text.dense),
          const SizedBox(height: AppSpace.xs),
          ReadOnlyText(
            // 原文不 trim：空白也是用户输入的一部分；只在字符为空时如实提示。
            body.isEmpty ? '（正文为空）' : body,
            style: text.body,
          ),
        ],
      ),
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
/// 本类是该签名的薄封装，实现与读取/修改语义完全由 [JournalReadPage] 提供，不复制视图。
class JournalDetailPage extends StatelessWidget {
  const JournalDetailPage({
    super.key,
    required this.id,
    this.repository,
    this.navigator,
    this.clock,
    this.businessTime,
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

  @override
  Widget build(BuildContext context) => JournalReadPage(
    journalId: id,
    repository: repository,
    navigator: navigator,
    clock: clock,
    businessTime: businessTime,
  );
}
