import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/audit/audit_controller.dart';
import '../features/audit/audit_models.dart';
import '../features/audit/audit_repository.dart';
import '../features/audit/audit_stats_controller.dart';
import '../features/audit/audit_texts.dart';
import '../features/audit/widgets/audit_filter_bar.dart';
import '../features/audit/widgets/audit_stats_panel.dart';
import '../features/audit/widgets/audit_table.dart';
import '../shell/admin_session.dart';

/// 管理端系统日志页（`/audit`）。
///
/// - 只读：没有新增、修改、删除、清空或导出动作；
/// - 展示服务端已提交业务写操作的最小安全字段：时刻、操作者姓名/职位快照、
///   固定动作、目标与按需的关联类型/id；
/// - 筛选与分页全部使用服务端结果；空、失败、无权限与加载中互相区分；
/// - 页面可见性不代替授权：服务端 403 时整页进入无权限态，不留旧行、旧总数
///   或旧加载态。
class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({
    super.key,
    this.repository = const UnavailableAdminAuditRepository(),
    this.clock,
    this.businessTime,
    this.pageSize = AuditQuery.defaultPageSize,
    this.onBack,
  });

  static const Key listKey = ValueKey<String>('audit-list');
  static const Key previousPageKey = ValueKey<String>('audit-page-previous');
  static const Key nextPageKey = ValueKey<String>('audit-page-next');
  static const Key returnHomeKey = ValueKey<String>('audit-return-home');

  final AdminAuditRepository repository;

  /// 业务日期时钟；测试注入固定时刻。
  final DateTime Function()? clock;

  /// 业务时区；省略时读取构建配置。
  final BusinessTime? businessTime;

  final int pageSize;

  /// 返回动作；为空时使用路由/导航栈。
  final VoidCallback? onBack;

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  late AuditController _controller;
  late AuditStatsController _statsController;
  AuditFailure? _reportedAdmissionDenial;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    _statsController = _createStatsController();
    _controller.addListener(_onControllerChanged);
    _statsController.addListener(_onControllerChanged);
    unawaited(_controller.loadInitial());
    unawaited(_statsController.load());
  }

  @override
  void didUpdateWidget(covariant AdminAuditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.repository, widget.repository) &&
        oldWidget.clock == widget.clock &&
        oldWidget.businessTime == widget.businessTime &&
        oldWidget.pageSize == widget.pageSize) {
      return;
    }
    _controller.removeListener(_onControllerChanged);
    _statsController.removeListener(_onControllerChanged);
    _controller.dispose();
    _statsController.dispose();
    _controller = _createController();
    _statsController = _createStatsController();
    _controller.addListener(_onControllerChanged);
    _statsController.addListener(_onControllerChanged);
    unawaited(_controller.loadInitial());
    unawaited(_statsController.load());
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _statsController.removeListener(_onControllerChanged);
    _controller.dispose();
    _statsController.dispose();
    super.dispose();
  }

  AuditController _createController() => AuditController(
    repository: widget.repository,
    businessTime: widget.businessTime,
    clock: widget.clock,
    pageSize: widget.pageSize,
  );

  AuditStatsController _createStatsController() =>
      AuditStatsController(repository: widget.repository);

  /// 服务端明确拒绝管理端准入时交给外壳统一处理；普通业务 403 不退出登录。
  void _onControllerChanged() {
    for (final AuditFailure? failure in <AuditFailure?>[
      _controller.failure,
      _statsController.failure,
    ]) {
      if (failure == null ||
          failure.kind != AuditFailureKind.admissionDenied ||
          identical(failure, _reportedAdmissionDenial)) {
        continue;
      }
      _reportedAdmissionDenial = failure;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AdminSessionScope.reportAdmissionDenied(
          context,
          AdminDenialReason.downgradedToEmployee,
        );
      });
      return;
    }
  }

  void _handleBack() {
    final VoidCallback? injected = widget.onBack;
    if (injected != null) {
      injected();
      return;
    }
    if (GoRouter.maybeOf(context) != null) {
      context.go('/');
      return;
    }
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  AsyncPhase get _asyncPhase {
    return switch (_controller.phase) {
      AuditPagePhase.idle || AuditPagePhase.loading => AsyncPhase.loading,
      AuditPagePhase.ready => AsyncPhase.ready,
      AuditPagePhase.empty => AsyncPhase.empty,
      AuditPagePhase.failed => AsyncPhase.failed,
      AuditPagePhase.denied => AsyncPhase.denied,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  _controller,
                  _statsController,
                ]),
                builder: (BuildContext context, Widget? child) =>
                    _buildBody(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isDenied || _statsController.isDenied) {
      return _buildDenied(context);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return ListView(
            key: AdminAuditPage.listKey,
            children: <Widget>[
              AuditFilterBar(controller: _controller),
              const SizedBox(height: AppSpace.xs),
              if (_controller.phase == AuditPagePhase.ready) ...<Widget>[
                _buildSummary(context),
                AuditTable(
                  items: _controller.items,
                  businessTime: _controller.businessTime,
                ),
                _buildPager(context),
              ] else
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 280),
                  child: AsyncRegion(
                    phase: _asyncPhase,
                    loadingLabel: AuditTexts.loadingLabel,
                    emptyTitle: AuditTexts.emptyTitle,
                    emptyMessage: AuditTexts.emptyMessage,
                    errorTitle: AuditTexts.errorTitle,
                    errorMessage: _controller.failure?.description,
                    onRetry: _controller.phase == AuditPagePhase.failed
                        ? _retry
                        : null,
                  ),
                ),
              ExpansionTile(
                title: const Text('操作统计'),
                children: <Widget>[
                  AuditStatsPanel(
                    controller: _statsController,
                    onRetry: _retryStats,
                  ),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AuditFilterBar(controller: _controller),
            const SizedBox(height: AppSpace.xs),
            if (_controller.phase == AuditPagePhase.ready) ...<Widget>[
              _buildSummary(context),
              const SizedBox(height: AppSpace.xs),
            ],
            Expanded(
              child: PaperCard(
                outerBorder: true,
                padding: EdgeInsets.zero,
                clip: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView(
                    key: AdminAuditPage.listKey,
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    children: <Widget>[
                      if (_controller.phase ==
                          AuditPagePhase.ready) ...<Widget>[
                        AuditTable(
                          items: _controller.items,
                          businessTime: _controller.businessTime,
                        ),
                        const SizedBox(height: AppSpace.md),
                        _buildPager(context),
                        const SizedBox(height: AppSpace.md),
                      ] else
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 280),
                          child: AsyncRegion(
                            phase: _asyncPhase,
                            loadingLabel: AuditTexts.loadingLabel,
                            emptyTitle: AuditTexts.emptyTitle,
                            emptyMessage: AuditTexts.emptyMessage,
                            errorTitle: AuditTexts.errorTitle,
                            errorMessage: _controller.failure?.description,
                            onRetry: _controller.phase == AuditPagePhase.failed
                                ? _retry
                                : null,
                          ),
                        ),
                      ExpansionTile(
                        title: const Text('操作统计'),
                        children: <Widget>[
                          AuditStatsPanel(
                            controller: _statsController,
                            onRetry: _retryStats,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummary(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final int total = _controller.total ?? _controller.items.length;
    // 两段说明在宽屏保持左右两端；窄屏或放大字号时允许换行，不互相挤出。
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xxs,
      children: <Widget>[
        Text(
          AuditTexts.countSummary(total: total),
          style: styles.dense.copyWith(color: colors.inkMuted),
        ),
        if (_controller.last && _controller.items.isNotEmpty)
          Text(
            AuditTexts.lastPageLabel,
            style: styles.dense.copyWith(color: colors.inkMuted),
          ),
      ],
    );
  }

  Widget _buildPager(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    // 翻页按钮保持右对齐；窄屏放不下时按顺序换行，页码与两端按钮仍可达。
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs,
      children: <Widget>[
        PaperButton(
          key: AdminAuditPage.previousPageKey,
          label: AuditTexts.previousPageLabel,
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.chevronLeft,
          onPressed: _controller.hasPreviousPage ? _previousPage : null,
        ),
        Text(
          AuditTexts.pageLabel(_controller.page),
          style: styles.dense.copyWith(color: colors.inkMuted),
        ),
        PaperButton(
          key: AdminAuditPage.nextPageKey,
          label: AuditTexts.nextPageLabel,
          variant: PaperButtonVariant.secondary,
          icon: PaperGlyph.chevronRight,
          onPressed: _controller.hasNextPage ? _nextPage : null,
        ),
      ],
    );
  }

  Widget _buildDenied(BuildContext context) {
    final AuditFailure? failure = _controller.isDenied
        ? _controller.failure
        : _statsController.failure;
    final AuditFailureKind kind = failure?.kind ?? AuditFailureKind.forbidden;
    return AsyncRegion(
      phase: AsyncPhase.denied,
      deniedTitle: AuditTexts.deniedTitleOf(kind),
      deniedMessage: AuditTexts.deniedMessageOf(kind),
      deniedAction: PaperButton(
        key: AdminAuditPage.returnHomeKey,
        label: AuditTexts.returnHomeLabel,
        variant: PaperButtonVariant.secondary,
        icon: PaperGlyph.back,
        onPressed: _handleBack,
        semanticHint: '返回管理端首页',
      ),
    );
  }

  void _retry() {
    unawaited(_controller.retry());
  }

  void _retryStats() {
    unawaited(_statsController.retry());
  }

  void _previousPage() {
    unawaited(_controller.previousPage());
  }

  void _nextPage() {
    unawaited(_controller.nextPage());
  }
}
