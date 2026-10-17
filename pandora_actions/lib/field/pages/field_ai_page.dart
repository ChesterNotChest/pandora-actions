import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
// 页面只从 paper_ui.dart 取公共控件（含 FieldPageFrameState —— 数据区重试入口，
// 该 owner 已把它加入 barrel 导出清单）。
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/ai/ai_analysis_controller.dart';
import '../features/ai/ai_analysis_models.dart';
import '../features/ai/ai_analysis_repository.dart';
import '../features/ai/ai_copy.dart';
import '../features/ai/ai_format.dart';
import '../features/ai/ai_keys.dart';
import '../features/ai/ai_notice.dart';
import '../features/ai/ai_objective_panel.dart';
import '../features/ai/ai_objective_stats.dart';
import '../features/ai/ai_section_card.dart';
import '../navigation/field_page_visibility.dart';

/// 员工端 AI 分析页（底部入口 `/ai`）。
///
/// 页面只做三件事：
///
/// 1. 呈现**客观数据** —— 任务的时间与状态、日志的记录情况。完成率按
///    `backend--task` 的东八区当前自然月口径（分子已关闭、分母进行中 + 已关闭，
///    待审核与已驳回不计入；分母为零显示「暂无可统计任务」而非 `0%`）；
///    数据由系统中的任务与日志计算得出，页面没有录入入口。
/// 2. 用「个人画像」「近期建议」「职业规划建议」三个独立板块呈现报告原文的
///    `portrait` / `recentAdvice` / `careerAdvice` 三个固定字段；各板块默认显示
///    对应原文**首个要点的完整文本**作摘要，可独立展开 / 收起，多个板块可同时展开。
/// 3. 注明报告日期（`YYYY.MM.DD 周X`，星期真实）并如实呈现「没有报告」与
///    「本次生成失败」—— 生成失败时旧报告仍按其自身日期可读，不被标为本次结果。
///
/// 页面**没有**手动生成、失败重生入口：报告由系统在日志保存后自动触发（Q-79 暂缓），
/// 下拉刷新只重新读取，不重新发起模型生成。页面也不提供查询他人的入口，
/// 读取主体与可见范围由服务端按权限矩阵判定。
///
/// [repository] 未注入时使用 [UnavailableAiAnalysisRepository]，它会**如实失败**，
/// 不返回空结果或演示数据冒充成功。
class FieldAiPage extends StatefulWidget {
  const FieldAiPage({super.key, this.repository, this.clock});

  /// 可选注入的应用层端口；为 `null` 时使用未连接实现（显式失败）。
  final AiAnalysisRepository? repository;

  /// 可选时钟，仅供测试注入确定性的「当前自然月 / 今天」。
  final DateTime Function()? clock;

  @override
  State<FieldAiPage> createState() => _FieldAiPageState();
}

class _FieldAiPageState extends State<FieldAiPage> {
  late final AiAnalysisController _controller;

  /// 页面框架句柄：数据区重试走 [FieldPageFrameState.retry]，
  /// 与下拉手势复用同一个刷新指示与同一份加载协调（不叠加第二个指示）。
  final GlobalKey<FieldPageFrameState> _frameKey =
      GlobalKey<FieldPageFrameState>();

  @override
  void initState() {
    super.initState();
    _controller = AiAnalysisController(
      repository: widget.repository ?? const UnavailableAiAnalysisRepository(),
      clock: widget.clock,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 可见性约束（frontend--field-navigation）：不可见时不发起只有可见时才需要的读取；
    // 加载中离开可见范围时按真实原因结束「进行中」，不留常驻加载态。
    if (!FieldPageVisibilityScope.isPageVisible(context)) {
      _controller.invalidate(
        FieldPageVisibilityScope.maybeOf(context)?.invalidationReason ??
            'hidden',
      );
      return;
    }
    unawaited(_controller.loadIfNeeded());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  AsyncPhase get _asyncPhase {
    // 权限被拦截与读取失败分开：不把「无权查看」呈现成「读取失败」，
    // 也不因为已有旧内容就继续显示可能已无权查看的报告。
    if (_controller.isDenied) return AsyncPhase.denied;
    switch (_controller.loadPhase) {
      case LoadPhase.idle:
      case LoadPhase.loading:
        return AsyncPhase.loading;
      case LoadPhase.refreshing:
      case LoadPhase.ready:
        return AsyncPhase.ready;
      case LoadPhase.failed:
        // 已有内容时失败不遮旧内容：改为在内容上方如实提示并可再次尝试。
        return _controller.hasData ? AsyncPhase.ready : AsyncPhase.failed;
      case LoadPhase.stale:
        return _controller.hasData ? AsyncPhase.ready : AsyncPhase.loading;
    }
  }

  String get _failureMessage =>
      _controller.failure?.userMessage ?? AiCopy.loadFailedFallbackMessage;

  /// 数据区重试：复用页面框架的刷新协调（同一刷新指示、同一加载协调）。
  Future<void> _retry() async {
    await _frameKey.currentState?.retry();
  }

  @override
  Widget build(BuildContext context) {
    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) =>
          _buildPage(context, visible),
    );
  }

  Widget _buildPage(BuildContext context, bool visible) {
    final AiObjectiveData? objective = _controller.objective;

    return FieldPageFrame(
      key: _frameKey,
      isVisible: visible,
      // 下拉刷新只重新读取现有客观数据与报告，不借此重新发起模型生成。
      onRefresh: _controller.refresh,
      header: PageHeader(
        // 页眉只承载真实业务上下文（当前统计月份），不重复栏目名、不放刷新按钮。
        contextLabel: objective == null
            ? null
            : aiMonthLabel(objective.task.month),
      ),
      // 已有内容时的刷新进行中提示走共用 AsyncRegion.isRefreshing
      // （该 owner 已修好「可滚动 child 拿到无界高度」的缺陷：改成 LayoutBuilder +
      // Flexible(loose) 给出有界高度，见 core/ui/paper_feedback.dart）。
      // 正文是 ListView，已有回归用例钉住「刷新进行中不抛布局异常」。
      child: AsyncRegion(
        phase: _asyncPhase,
        isRefreshing: _controller.isRefreshing,
        onRetry: _retry,
        loadingLabel: AiCopy.loadingLabel,
        errorTitle: AiCopy.loadFailedTitle,
        errorMessage: _failureMessage,
        deniedTitle: AiCopy.deniedTitle,
        deniedMessage: AiCopy.deniedMessage,
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.fieldPage),
          children: <Widget>[
            if (_controller.loadPhase == LoadPhase.failed &&
                _controller.hasData &&
                !_controller.isDenied)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AiNotice(
                  key: AiKeys.refreshFailureBanner,
                  title: AiCopy.loadFailedTitle,
                  message: _failureMessage,
                  action: PaperButton(
                    label: AiCopy.retryLabel,
                    variant: PaperButtonVariant.secondary,
                    onPressed: _retry,
                  ),
                ),
              ),
            if (objective != null) AiObjectivePanel(objective: objective),
            const SizedBox(height: AppSpace.md),
            _buildReportArea(context),
          ],
        ),
      ),
    );
  }

  Widget _buildReportArea(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AiReport? report = _controller.report;
    final AiGenerationFailure? generationFailure =
        _controller.generationFailure;

    return Column(
      key: AiKeys.reportArea,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(AiCopy.reportTitle, style: styles.section),
        const SizedBox(height: AppSpace.sm),
        if (generationFailure != null) ...<Widget>[
          AiNotice(
            key: AiKeys.generationFailureBanner,
            title: AiCopy.generationFailedTitle,
            message: _generationFailureMessage(report, generationFailure),
            // 不提供重试 / 重新生成：Q-79 已暂缓手动生成与失败重生。
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (report != null) ...<Widget>[
          Text(
            AiCopy.reportDate(aiDayLabel(report.reportDate)),
            key: AiKeys.reportDateLine,
            style: styles.body,
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        for (final AiSection section in AiSection.values) ...<Widget>[
          AiSectionCard(
            section: section,
            report: report,
            expanded: _controller.isExpanded(section),
            onToggle: () => _controller.toggleSection(section),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
      ],
    );
  }

  String _generationFailureMessage(
    AiReport? report,
    AiGenerationFailure failure,
  ) {
    final List<String> lines = <String>[failure.message];
    if (report != null) {
      // 旧报告仍按其自身报告日期可读，绝不被标为本次生成的结果。
      lines.add(
        AiCopy.generationFailedOldReport(aiDayLabel(report.reportDate)),
      );
    } else {
      lines.add(AiCopy.generationFailedNoReport);
    }
    lines.add(AiCopy.generationRetryNotOffered);
    return lines.join('\n');
  }
}
