import 'dart:convert';

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session.dart';
import '../../core/session/session_scope.dart';

/// 员工端 AI 分析页。
///
/// 页面呈现四样东西：**客观数据**、**画像**、**近期建议**、**职业规划建议**。
/// 前一样由系统中的任务与日志算出，后三样由外部大模型服务产出。
///
/// ⚠️ **不降级、禁止旁路**（openspec/specs/ai-insight 的末两条）。本页因此
/// 没有、也不会有以下几样东西：
///   - 没有本地拼的报告，没有按规则套模板的「分析结果」；
///   - 报告取不到时，如实显示服务端给的 `reportUnavailableReason`，
///     不编一份出来让它看起来能用；
///   - 分析失败时，把服务端那句错误原样显示出来，而不是兜一个空报告。
///
/// 这一页没有「必须点一下才有分析」的设计：日志保存后服务端自动走完拆解与
/// 分析（见 journal 规格的「触发时机为日志变动之后」），页面上的按钮只是
/// 「重新分析」，取不到结果时的补救入口。
class FieldAiPage extends StatefulWidget {
  const FieldAiPage({super.key});

  @override
  State<FieldAiPage> createState() => _FieldAiPageState();
}

class _FieldAiPageState extends State<FieldAiPage> {
  InsightView? _insight;
  bool _loading = true;
  String? _error;

  /// 重新分析是否在跑。跑的时候按钮要禁用，否则会连着触发几次模型调用。
  bool _analyzing = false;

  /// 这一次重新分析失败的原因。与 [_error] 分开：_error 是「页面没取到数据」，
  /// 这里是「分析与上一次取到的数据并存」时的那次失败。
  String? _analyzeError;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首帧才取得到 SessionScope（initState 阶段 InheritedWidget 还没挂上）。
    if (_started) return;
    _started = true;
    _load();
  }

  /// 取已有报告与客观数据。报告可能为空 —— 那也是一种结果，照实呈现。
  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await _dispatch(session, session.api.apiAiInsightGet);
    if (!mounted) return;

    setState(() {
      _loading = false;
      if (res == null) {
        // 会话已交回登录页，这一页不必再摆出任何东西。
        return;
      }
      if (res.body?.success == true) {
        _insight = res.body?.data;
        _error = null;
      } else {
        _error = _failureOf(res, res.body?.error);
      }
    });
  }

  /// 重新开展一次分析。
  ///
  /// 模型不可用时服务端返回错误（不是一份替代结果），这里把它原样显示出来。
  /// 客户端**不兜底**：宁可就显示失败，也不要一个看起来能用、实际不是模型
  /// 产出的结果。
  Future<void> _analyze() async {
    if (_analyzing) return;
    final session = SessionScope.of(context);
    setState(() {
      _analyzing = true;
      _analyzeError = null;
    });

    final res = await _dispatch(session, session.api.apiAiAnalyzePost);
    if (!mounted) return;

    setState(() {
      _analyzing = false;
      if (res == null) return;
      if (res.body?.success == true && res.body?.data != null) {
        _insight = res.body?.data;
        _error = null;
      } else {
        _analyzeError = _failureOf(res, res.body?.error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_outlined, size: 20),
            SizedBox(width: 8),
            Text('AI 分析'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: '重新取一次',
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _ErrorView(message: _error!, onRetry: _load);
    }

    final insight = _insight;
    if (insight == null) {
      return const Center(child: _Hint('服务端没有返回分析数据。'));
    }

    final report = insight.report;
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _objectiveCard(context, insight.objective),
          const SizedBox(height: 16),
          if (report == null)
            _reportMissingCard(context, insight.reportUnavailableReason)
          else ...[
            // 一行日期把下面三节收成「同一天的那一份报告」。原先它挂在末尾，
            // 读者读到那儿才知道看的是哪天的 —— 它其实是这三节的抬头。
            _reportDateLine(context, report),
            const SizedBox(height: 8),
            _ReportSection(
              title: '画像',
              caption: '模型依据你的日志，结合年龄、职位、职称与 MBTI 写出',
              icon: Icons.face_outlined,
              accent: scheme.primary,
              body: report.portrait,
            ),
            const SizedBox(height: 12),
            _ReportSection(
              title: '近期建议',
              caption: '针对手头这些事给出的下一步',
              icon: Icons.tips_and_updates_outlined,
              accent: scheme.tertiary,
              body: report.recentAdvice,
            ),
            const SizedBox(height: 12),
            _ReportSection(
              title: '职业规划建议',
              caption: '面向更长一段时间的走向',
              icon: Icons.route_outlined,
              accent: scheme.secondary,
              body: report.careerAdvice,
            ),
          ],
          if (_analyzeError != null) ...[
            const SizedBox(height: 16),
            _analyzeErrorCard(context),
          ],
          const SizedBox(height: 20),
          _analyzeButton(context),
          const SizedBox(height: 8),
          const _Hint('分析由外部大模型服务产出，不提供本地兜底；服务不可用时这里会显示失败原因。'),
        ],
      ),
    );
  }

  /// 客观数据：任务的时间与状态、日志的记录情况。
  ///
  /// 这些值都由系统中的既有记录算出，不需要用户另行录入。「完成率」按
  /// **已关闭占比**计 —— 任务没有独立于「已关闭」的完成态（见 task-management）。
  Widget _objectiveCard(BuildContext context, ObjectiveData? objective) {
    if (objective == null) {
      return _SectionCard(title: '客观数据', child: const _Hint('暂时没有可呈现的数据。'));
    }

    final total = objective.taskTotal ?? 0;
    final closed = objective.taskClosed ?? 0;
    final inProgress = objective.taskInProgress ?? 0;
    final ratio = objective.closedRatio ?? 0;

    return _SectionCard(
      title: '客观数据',
      caption: '由系统中的任务与日志算出，不需要你另行录入',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 16,
            children: [
              _Stat(label: '任务总数', value: '$total'),
              _Stat(label: '进行中', value: '$inProgress'),
              _Stat(label: '已关闭', value: '$closed'),
              _Stat(label: '已关闭占比', value: '${(ratio * 100).round()}%'),
              _Stat(label: '日志数', value: '${objective.journalCount ?? 0}'),
              _Stat(label: '日志条数', value: '${objective.entryCount ?? 0}'),
            ],
          ),
          const SizedBox(height: 20),
          Text('近 14 天每日新建任务数', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          _TaskSeriesChart(series: objective.taskSeries ?? const <DayCount>[]),
        ],
      ),
    );
  }

  /// 报告日期。三节共用一个抬头，故它落在三节之前。
  Widget _reportDateLine(BuildContext context, ReportView report) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(Icons.event_note_outlined, size: 14, color: theme.colorScheme.outline),
        const SizedBox(width: 6),
        Text(
          '报告日期 ${_ymd(report.reportDate)}',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline),
        ),
      ],
    );
  }

  /// 报告为空时的样子。
  ///
  /// 服务端此时给一句 `reportUnavailableReason`，页面原样用它 —— 不编一份
  /// 报告，也不把空报告画成「分析中」。
  Widget _reportMissingCard(BuildContext context, String? reason) {
    final scheme = Theme.of(context).colorScheme;
    return _SectionCard(
      title: '分析报告',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hourglass_empty, size: 20, color: scheme.outline),
              const SizedBox(width: 8),
              Text('还没有分析结果', style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 8),
          _Hint(
            (reason ?? '').trim().isEmpty ? '当天还没有属于你的分析报告。' : reason!.trim(),
          ),
        ],
      ),
    );
  }

  Widget _analyzeErrorCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: 20,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Text(
                  '分析未完成',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: scheme.onErrorContainer),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _analyzeError!,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ],
        ),
      ),
    );
  }

  Widget _analyzeButton(BuildContext context) {
    return FilledButton.icon(
      onPressed: _analyzing ? null : _analyze,
      icon: _analyzing
          ? const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.autorenew),
      label: Text(_analyzing ? '分析中……' : '重新分析'),
    );
  }
}

/// 近两周每日新建任务数的小柱状图。
///
/// 不引图表库：本工程要在内网自包含运行，为一个 14 根的柱子多一个依赖不划算。
class _TaskSeriesChart extends StatelessWidget {
  const _TaskSeriesChart({required this.series});

  final List<DayCount> series;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (series.isEmpty) {
      return const _Hint('没有可用于绘制的数据。');
    }

    final maxCount = series.fold<int>(0, (acc, item) {
      final count = item.count ?? 0;
      return count > acc ? count : acc;
    });
    if (maxCount == 0) {
      return const _Hint('近两周没有新建任务。');
    }

    return SizedBox(
      height: 96,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final item in series)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${item.count ?? 0}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          // 高度因子为零时柱子消失，那正是「这天没有新任务」。
                          heightFactor: (item.count ?? 0) / maxCount,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _dayOf(item.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── 报告的排版 ──────────────────────────────────────────────────

/// 报告的一节：抬头（图标 + 标题 + 一句话说明 + 本色）+ 排过版的正文。
///
/// 报告的构成（客观数据、画像、近期建议、职业规划建议）由 ai-insight 规格
/// 定死，这里只是让每一节长得像「一节」—— 有抬头、有边界、正文有层次 ——
/// 而不是三块平铺的长文本。每节一个本色（画像＝主题色、近期建议＝第三色、
/// 职业规划＝第二色），三节因此一眼分得开。
class _ReportSection extends StatelessWidget {
  const _ReportSection({
    required this.title,
    required this.caption,
    required this.icon,
    required this.accent,
    required this.body,
  });

  final String title;
  final String caption;
  final IconData icon;
  final Color accent;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = (body ?? '').trim();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            color: accent.withValues(alpha: 0.06),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 17, color: accent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: accent, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: text.isEmpty
                // 模型给了空串也是事实，照实说「这一段为空」而不是替它写一段。
                ? const _Hint('（模型这次没有给出内容）')
                : _ReportBody(text: text, accent: accent),
          ),
        ],
      ),
    );
  }
}

/// 报告正文的排版。
///
/// 模型返回的是**一次性 JSON 里的一段长字符串**（键固定为 portrait /
/// recentAdvice / careerAdvice，见 ai-insight 规格），原样铺在一个 Text 里
/// 就是三面墙。它内部其实常自带结构 —— 小标题、分点、编号 —— 只是换行与
/// 记号混在同一个字符串里。
///
/// 这里**只重排，不改写**：不增删一个字、不把任何一句挪到别处、不替模型起
/// 标题或改写要点。认得出的结构照着排，认不出的原样成段；万一某一版模型输出
/// 换了个写法，最坏的结果是排版朴素，绝不是内容对不上。规格末两条的
/// 「不降级、禁止旁路」管的是数据来源，这里连呈现也不越界。
class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.text, required this.accent});

  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocks = _reportBlocks(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++)
          _block(context, theme, blocks[i], first: i == 0),
      ],
    );
  }

  Widget _block(
    BuildContext context,
    ThemeData theme,
    _Block block, {
    required bool first,
  }) {
    final scheme = theme.colorScheme;
    switch (block.kind) {
      case _BlockKind.divider:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1),
        );
      case _BlockKind.heading:
        return Padding(
          padding: EdgeInsets.only(top: first ? 0 : 12, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 一小段色条：小标题与正文因此不必靠字号差去分。
              Container(
                width: 3,
                height: 15,
                margin: const EdgeInsets.only(top: 2, right: 8),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: _rich(
                  block.text,
                  theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  scheme,
                ),
              ),
            ],
          ),
        );
      case _BlockKind.bullet:
        return Padding(
          padding: EdgeInsets.only(top: first ? 0 : 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (block.marker.isEmpty)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 9, left: 3, right: 11),
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                )
              else
                // 模型自己编的号原样带出（一、／1.／(2)），不替它重排。
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    block.marker,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      height: 1.7,
                    ),
                  ),
                ),
              Expanded(
                child: _rich(
                  block.text,
                  theme.textTheme.bodyMedium?.copyWith(height: 1.7),
                  scheme,
                ),
              ),
            ],
          ),
        );
      case _BlockKind.paragraph:
        return Padding(
          padding: EdgeInsets.only(top: first ? 0 : 11),
          child: _rich(
            block.text,
            theme.textTheme.bodyMedium?.copyWith(height: 1.7),
            scheme,
          ),
        );
    }
  }

  Widget _rich(String text, TextStyle? style, ColorScheme scheme) {
    final base = (style ?? const TextStyle()).copyWith(color: scheme.onSurface);
    return Text.rich(TextSpan(children: _inlineSpans(text, base, accent)));
  }
}

/// 正文里的一段文本切成的形态。
enum _BlockKind {
  /// 小标题：Markdown 的井号，或短到像标题、且不以句末标点收尾的一行。
  heading,

  /// 分点：行首带记号，或一行里挤着多个中文序数/数字序数。
  bullet,

  /// 其余按段落。
  paragraph,

  /// 分隔线（`---` / `***`）。
  divider,
}

class _Block {
  const _Block(this.kind, this.text, [this.marker = '']);

  final _BlockKind kind;
  final String text;

  /// 分点自带的记号（`一、`、`1.`、`(2)`）。原样带出，不替模型重编号。
  final String marker;
}

/// 把一段文本切成块。空行只用来断段，不进块 —— 除此之外一个字符都不动。
List<_Block> _reportBlocks(String raw) {
  final blocks = <_Block>[];
  for (final rawLine in raw.replaceAll('\r\n', '\n').split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    blocks.addAll(_blocksOfLine(line));
  }
  return blocks;
}

List<_Block> _blocksOfLine(String line) {
  if (_dividerLine.hasMatch(line)) {
    return const [_Block(_BlockKind.divider, '')];
  }

  final hashed = _hashHeading.firstMatch(line);
  if (hashed != null) {
    final text = hashed.group(1)!.trim();
    return text.isEmpty ? const [] : [_Block(_BlockKind.heading, text)];
  }

  final ordered = _splitByOrdinals(line);
  if (ordered != null) return ordered;

  final dash = _dashBullet.firstMatch(line);
  if (dash != null) {
    final text = dash.group(1)!.trim();
    return text.isEmpty ? const [] : [_Block(_BlockKind.bullet, text)];
  }

  if (_looksLikeHeading(line)) return [_Block(_BlockKind.heading, line)];
  return [_Block(_BlockKind.paragraph, line)];
}

/// 一行里挤着的中文序数／数字序数分点，拆成一条条。
///
/// 模型有时把三四个分点写成一行（「一、… 二、… 三、…」），原样铺出来就是
/// 一段看不出分点的长文。这里只在**行首**或**句末标点之后**的记号处切开，
/// 且记号必须是 `一、`／`1.`／`(2)` 这类形态；认不出就返回 null，交给
/// 单行的那几条路。切开也只是多几个换行，不会多出或少掉一个字。
List<_Block>? _splitByOrdinals(String line) {
  final marks = <RegExpMatch>[];
  for (final match in _ordinal.allMatches(line)) {
    if (!_atClauseStart(line, match.start)) continue;
    marks.add(match);
  }
  if (marks.isEmpty) return null;

  final blocks = <_Block>[];
  final lead = line.substring(0, marks.first.start).trim();
  if (lead.isNotEmpty) blocks.add(_Block(_BlockKind.paragraph, lead));

  for (var i = 0; i < marks.length; i++) {
    final end = i + 1 < marks.length ? marks[i + 1].start : line.length;
    final text = line.substring(marks[i].end, end).trim();
    final marker = marks[i].group(0)!.trim();
    if (text.isNotEmpty) blocks.add(_Block(_BlockKind.bullet, text, marker));
  }
  return blocks.isEmpty ? null : blocks;
}

/// 这个位置算不算一个条款的开头 —— 行首，或紧跟句末标点之后。
bool _atClauseStart(String line, int index) {
  if (index == 0) return true;
  return '。！？；：.!?;:'.contains(line[index - 1]);
}

/// 短、且不以句末标点收尾的一行，按小标题排。除此以外一律当段落 ——
/// 宁可把标题排成段落，也不要把一句话排成标题。
bool _looksLikeHeading(String line) {
  if (line.length > 24) return false;
  final body = line.endsWith('：') || line.endsWith(':')
      ? line.substring(0, line.length - 1)
      : line;
  if (body.isEmpty) return false;
  return !body.contains(RegExp(r'[。！？；;!?]'));
}

/// 行内的一点强调。两处，都不改一个字：
///
/// - 模型自己标的重：Markdown 的 `**…**`。记号去掉，那一段加粗。
/// - 模型自己写出的可量化处：`3 个月`、`20%` 这样的数字带量词 —— 一段建议里
///   的抓手就是这些，给主题色。
///
/// 认不出记号时原样返回，文本一个字符不差。
List<TextSpan> _inlineSpans(String text, TextStyle base, Color accent) {
  final spans = <TextSpan>[];
  var index = 0;
  for (final match in _bold.allMatches(text)) {
    if (match.start > index) {
      spans.addAll(_quantities(text.substring(index, match.start), base, accent));
    }
    spans.add(
      TextSpan(
        text: match.group(1),
        style: base.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    index = match.end;
  }
  if (index < text.length) {
    spans.addAll(_quantities(text.substring(index), base, accent));
  }
  if (spans.isEmpty) spans.add(TextSpan(text: text, style: base));
  return spans;
}

List<TextSpan> _quantities(String text, TextStyle base, Color accent) {
  final spans = <TextSpan>[];
  var index = 0;
  for (final match in _quantity.allMatches(text)) {
    if (match.start > index) {
      spans.add(TextSpan(text: text.substring(index, match.start), style: base));
    }
    spans.add(
      TextSpan(
        text: match.group(0),
        style: base.copyWith(color: accent, fontWeight: FontWeight.w600),
      ),
    );
    index = match.end;
  }
  if (index < text.length) {
    spans.add(TextSpan(text: text.substring(index), style: base));
  }
  return spans;
}

final RegExp _dividerLine = RegExp(r'^([-*_]\s*){3,}$');
final RegExp _hashHeading = RegExp(r'^#{1,6}\s*(.+)$');
final RegExp _dashBullet = RegExp(r'^[-*•·]\s+(.*)$');
final RegExp _bold = RegExp(r'\*\*(.+?)\*\*');
final RegExp _ordinal = RegExp(
  r'[一二三四五六七八九十]{1,3}、'
  r'|\d{1,2}[、．](?=[^\d\s])'
  r'|\d{1,2}\.\s'
  r'|[（(]\d{1,2}[)）]',
);
final RegExp _quantity = RegExp(
  r'\d+(?:\.\d+)?\s*'
  r'(?:%|％|个月|小时|分钟|阶段|个|项|条|次|天|周|月|年|分|秒|人|倍|步)',
);

// ── 共用的小件 ──────────────────────────────────────────────────

/// 一节带标题的卡片。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.caption});

  final String title;
  final Widget child;

  /// 标题下的一句话说明。有它一节才说得清「这里是什么、从哪来」。
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(
                caption!,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// 客观数据里的一个数值。
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w600),
        ),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// 一句说明性的小字。空态与解释都走它，免得每处各写一套样式。
class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
    );
  }
}

/// 取不到数据时的样子。给一句能看的话和一个「重试」，不给空白页。
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: scheme.outline),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

// ── 接口与格式的小工具 ──────────────────────────────────────────

/// 发一次请求，并把「没法继续」的两种结局统一收口。
///
/// 契约客户端对非 2xx **不抛异常** —— 错误照样是一份 ApiResponse 响应体，
/// 故业务错误由调用方读 `res.body?.error`。抛出来的只有链路层失败
/// （连不上、超时、响应不合契约）。
///
/// 判成功一律看服务端给的 `body.success`，不拿 HTTP 状态码当判据。
///
/// 返回 null 表示会话已经交回登录页：令牌失效（401）与链路失败都走这一步，
/// 由 [Session.handleUnauthorized] 清空会话，路由随即把人送回登录页。
///
/// ⚠️ 这段与 journal_page.dart 里的同名函数是重复的。两页各自需要它，而本
/// 工程暂不为两处共用建公共文件 —— 若第三处也要用，就该提到 core 里去了。
Future<Response<T>?> _dispatch<T>(
  Session session,
  Future<Response<T>> Function() send,
) async {
  try {
    final res = await send();
    if (res.statusCode == 401) {
      await session.handleUnauthorized();
      return null;
    }
    return res;
  } catch (_) {
    await session.handleUnauthorized();
    return null;
  }
}

/// 从失败的那次响应里取一句给用户看的话。
///
/// ⚠️ 失败体的位置与直觉不同：**非 2xx 时 `body` 是 null**，响应体在
/// `res.error` 里（chopper 的约定 —— `Response.body` 只有 2xx 才有值）。而本
/// 工程的契约客户端没有配 `errorConverter`（见 core/api/api_client.dart），
/// 所以 `error` 里是**没解析过的响应体原文**。不自己解一次的话，「模型不可用」
/// 这类失败就只剩一句「服务端返回 502」—— 而这一页恰恰要把服务端那句失败
/// 原样显示出来（不降级、禁止旁路）。
///
/// [apiError] 供「2xx 但 success=false」这一种组合用；服务端目前不走这条路，
/// 留着只是不假设它永远不走。
String _failureOf(Response<dynamic> res, ApiError? apiError) {
  final message = apiError?.message;
  if (message != null && message.isNotEmpty) return message;
  final fromError = _messageIn(res.error);
  if (fromError != null && fromError.isNotEmpty) return fromError;
  return '服务端返回 ${res.statusCode}';
}

/// 从 chopper 的 `error` 里掏出一句话。它可能是已解析的 [ApiError]、Map，
/// 也可能是原文串（本工程就是这一种）。
String? _messageIn(Object? error) {
  if (error == null) return null;
  if (error is ApiError) return error.message;
  if (error is Map) {
    final nested = error['error'];
    if (nested is Map && nested['message'] is String) {
      return nested['message'] as String;
    }
    return error['message'] is String ? error['message'] as String : null;
  }
  if (error is String) {
    final text = error.trim();
    if (text.isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      // 不是 JSON（网关的错误页之类）—— 原文比「服务端返回 502」有用。
      return text;
    }
    // 是 JSON 就按结构找那句话；结构对不上时不再回落到原文，免得把一坨
    // JSON 摆给用户看。
    return _messageIn(decoded);
  }
  return null;
}

String _ymd(DateTime? date) => date == null
    ? '（日期缺失）'
    : '${date.year}-${_two(date.month)}-${_two(date.day)}';

String _two(int value) => value < 10 ? '0$value' : '$value';

/// 柱状图只标日 —— 14 根柱子的宽度放不下「2026-09-23」这样的完整日期。
String _dayOf(String? isoDate) {
  if (isoDate == null || isoDate.isEmpty) return '';
  final parts = isoDate.split('-');
  return parts.isEmpty ? isoDate : parts.last;
}
