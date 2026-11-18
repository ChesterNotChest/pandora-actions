import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
// 页面只从 paper_ui.dart 取公共控件（含 FieldPageFrameState —— 数据区重试入口，
// 该 owner 已把它加入 barrel 导出清单）。
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/ai/ai_analysis_controller.dart';
import '../features/ai/ai_analysis_models.dart';
import '../features/ai/ai_analysis_repository.dart';
import '../features/ai/ai_copy.dart';
import '../features/ai/ai_format.dart';
import '../features/ai/ai_keys.dart';
import '../features/ai/ai_month.dart';
import '../features/ai/ai_notice.dart';
import '../features/ai/ai_objective_panel.dart';
import '../features/ai/ai_objective_stats.dart';
import '../features/ai/ai_section_card.dart';
import '../features/calendar/calendar_month_picker.dart';
import '../navigation/field_page_visibility.dart';

/// 员工端 AI 分析页（底部入口 `/ai`）。
///
/// 页面只做三件事：
///
/// 1. 呈现**客观数据** —— 任务的时间与状态、日志的记录情况。任务只统计
///    本人有效关联且可查看的任务（`backend--task-user`），不把高层可见的他人
///    任务算进本人；任务统计月份可在任务卡内切换，默认东八区当前自然月。
///    完成率按 `backend--task` 的所选月份口径（分子已完成、分母进行中 + 已完成，
///    待审核与已驳回不计入；分母为零显示「暂无可统计任务」而非 `0%`）。
///    日志记录与「今天」始终按当前自然月，报告日期来自报告自身，二者都不随
///    任务统计月份变化；页面没有录入入口。
/// 2. 用「个人画像」「近期建议」「职业规划建议」三个独立板块呈现报告原文的
///    `portrait` / `recentAdvice` / `careerAdvice` 三个固定字段；各板块默认显示
///    对应原文**首个要点的完整文本**作摘要，可独立展开 / 收起，多个板块可同时展开。
/// 3. 注明报告日期（`YYYY.MM.DD 周X`，星期真实）并如实呈现「没有报告」与
///    「本次生成失败」—— 生成失败时旧报告仍按其自身日期可读，不被标为本次结果。
///    仅当服务端派生 `canRetry` 允许时，在失败提示内提供一次「重试」。
///
/// 页面**没有**任意手动生成入口：报告由系统在日志保存后自动触发；下拉刷新只
/// 重新读取，重试只针对服务端确认的本人当日最近一次失败生成。页面也不提供
/// 查询他人的入口，读取主体与可见范围由服务端按权限矩阵判定。
///
/// [repository] 未注入时使用 [UnavailableAiAnalysisRepository]，它会**如实失败**，
/// 不返回空结果或演示数据冒充成功。
class FieldAiPage extends StatefulWidget {
  const FieldAiPage({
    super.key,
    this.repository,
    this.clock,
    this.businessTime,
  });

  /// 可选注入的应用层端口；为 `null` 时使用未连接实现（显式失败）。
  final AiAnalysisRepository? repository;

  /// 可选时钟，仅供测试注入确定性的「当前自然月 / 今天」。
  final DateTime Function()? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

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
      businessTime: widget.businessTime,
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

  /// 任务统计月份选择：真实年月面板，确认后才生效。
  ///
  /// 只把结果交给控制器重算任务客观数据，不重新读取报告或日志，也不改变
  /// 报告日期、日志所属当前月或「今天」。
  Future<void> _pickTaskMonth() async {
    final AiObjectiveData? objective = _controller.objective;
    if (objective == null) return;

    final DateTime? selected = await CalendarMonthPickerDialog.show(
      context,
      initialMonth: objective.task.month.startLocalDate,
      today: _controller.today.asLocalDate,
    );
    if (!mounted || selected == null) return;

    _controller.selectTaskMonth(AiMonth(selected.year, selected.month));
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
      artMotif: CheerfulMotif.bulb,
      key: _frameKey,
      isVisible: visible,
      // 下拉刷新只重新读取现有客观数据与报告，不借此重新发起模型生成。
      onRefresh: _controller.refresh,
      // 任务统计月份入口放在任务卡内，入口语义只作用于任务统计与完成率；
      // 页眉不再挂一个容易被理解为整页/报告日期的月份。
      header: const PageHeader(showCheerfulArt: false),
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
            if (objective != null)
              AiObjectivePanel(
                objective: objective,
                onPickMonth: () => unawaited(_pickTaskMonth()),
              ),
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
    final bool inProgress = _controller.generationInProgress;
    final bool noContent = _controller.generationNoContent;
    final String? absentMessage = inProgress
        ? AiCopy.sectionGenerating
        : noContent
        ? AiCopy.sectionNoContent
        : null;

    return Column(
      key: AiKeys.reportArea,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(AiCopy.reportTitle, style: styles.section),
        const SizedBox(height: AppSpace.sm),
        if (inProgress) ...<Widget>[
          AiInfoNotice(
            key: AiKeys.generationInProgressBanner,
            title: AiCopy.generationInProgressTitle,
            message: report == null
                ? AiCopy.generationInProgressNoReport
                : AiCopy.generationInProgressOldReport(
                    aiDayLabel(report.reportDate),
                  ),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (noContent) ...<Widget>[
          AiInfoNotice(
            key: AiKeys.generationNoContentBanner,
            title: AiCopy.generationNoContentTitle,
            message: AiCopy.generationNoContentMessage,
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (generationFailure != null) ...<Widget>[
          AiNotice(
            key: AiKeys.generationFailureBanner,
            title: AiCopy.generationFailedTitle,
            message: _generationFailureMessage(report, generationFailure),
            // 重试入口只出现在生成失败区，且只由服务端 canRetry 决定是否出现；
            // 进行中/读取中禁用，防止连点。
            action: _controller.canRetryGeneration
                ? PaperButton(
                    key: AiKeys.generationRetryButton,
                    label: AiCopy.generationRetryLabel,
                    variant: PaperButtonVariant.secondary,
                    onPressed: _controller.canStartRetryGeneration
                        ? () => unawaited(_controller.retryGeneration())
                        : null,
                  )
                : null,
          ),
          if (_controller.retryFailure != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            AiNotice(
              key: AiKeys.generationRetryFailureBanner,
              title: AiCopy.generationRetryFailedTitle,
              message: _controller.retryFailure!.userMessage,
            ),
          ],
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
            absentMessage: absentMessage,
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
    return lines.join('\n');
  }
}
