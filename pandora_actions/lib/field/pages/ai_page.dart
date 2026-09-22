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
            _reportCard(context, '画像', report.portrait),
            const SizedBox(height: 12),
            _reportCard(context, '近期建议', report.recentAdvice),
            const SizedBox(height: 12),
            _reportCard(context, '职业规划建议', report.careerAdvice),
            const SizedBox(height: 8),
            Text(
              '报告日期 ${_ymd(report.reportDate)}',
              style: Theme.of(context).textTheme.bodySmall,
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

  Widget _reportCard(BuildContext context, String title, String? body) {
    final text = (body ?? '').trim();
    return _SectionCard(
      title: title,
      child: text.isEmpty
          // 模型给了空串也是事实，照实说「这一段为空」而不是替它写一段。
          ? const _Hint('（模型这次没有给出内容）')
          : Text(text, style: const TextStyle(height: 1.6)),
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

// ── 共用的小件 ──────────────────────────────────────────────────

/// 一节带标题的卡片。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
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
