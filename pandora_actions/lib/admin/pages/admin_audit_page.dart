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
      builder: (context, viewport) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final firstHeight = (viewport.maxHeight - 64).clamp(
          320.0 * scale,
          double.infinity,
        );
        return ListView(
          key: AdminAuditPage.listKey,
          children: [
            SizedBox(
              height: firstHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AuditFilterBar(controller: _controller, autoPageSize: true),
                  SizedBox(
                    height: 36 * scale,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildSummary(context),
                    ),
                  ),
                  Expanded(
                    child: PaperCard(
                      outerBorder: true,
                      padding: EdgeInsets.zero,
                      clip: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, space) {
                                final capacity =
                                    ((space.maxHeight - 44 * scale) /
                                            (56 * scale + 1))
                                        .floor()
                                        .clamp(1, 100);
                                if (_controller.pageSize != capacity ||
                                    _controller.phase == AuditPagePhase.idle) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) {
                                      unawaited(
                                        _controller.fitPageSize(capacity),
                                      );
                                    }
                                  });
                                }
                                if (_controller.phase == AuditPagePhase.ready &&
                                    _controller.pageSize == capacity) {
                                  return AuditTable(
                                    items: _controller.items,
                                    businessTime: _controller.businessTime,
                                    rowHeight:
                                        ((space.maxHeight - 44 * scale) /
                                                    capacity -
                                                1)
                                            .clamp(0.0, double.infinity),
                                  );
                                }
                                return AsyncRegion(
                                  phase: _controller.pageSize != capacity
                                      ? AsyncPhase.loading
                                      : _asyncPhase,
                                  loadingLabel: AuditTexts.loadingLabel,
                                  emptyTitle: AuditTexts.emptyTitle,
                                  emptyMessage: AuditTexts.emptyMessage,
                                  errorTitle: AuditTexts.errorTitle,
                                  errorMessage:
                                      _controller.failure?.description,
                                  onRetry:
                                      _controller.phase == AuditPagePhase.failed
                                      ? _retry
                                      : null,
                                );
                              },
                            ),
                          ),
                          _buildPager(context),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AuditStatsPanel(controller: _statsController, onRetry: _retryStats),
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
    final buttonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(76, 32),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      side: BorderSide(color: colors.inkMuted),
      foregroundColor: colors.ink,
      disabledForegroundColor: colors.inkMuted.withValues(alpha: .6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: styles.dense,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 24, 12),
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          OutlinedButton(
            key: AdminAuditPage.previousPageKey,
            style: buttonStyle,
            onPressed: _controller.hasPreviousPage ? _previousPage : null,
            child: const Text('上一页'),
          ),
          TextButton(
            key: const ValueKey('audit-page-jump'),
            onPressed: _controller.isReady && _controller.totalPages > 0
                ? _jumpToPage
                : null,
            child: Text(
              '第${_controller.page + 1}页/共${_controller.total == null ? '—' : _controller.totalPages}页',
              style: styles.dense,
            ),
          ),
          OutlinedButton(
            key: AdminAuditPage.nextPageKey,
            style: buttonStyle,
            onPressed: _controller.hasNextPage ? _nextPage : null,
            child: const Text('下一页'),
          ),
        ],
      ),
    );
  }

  Future<void> _jumpToPage() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => _AuditPageJumpDialog(
        current: _controller.page + 1,
        total: _controller.totalPages,
      ),
    );
    if (mounted && selected != null) await _controller.goToPage(selected);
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

class _AuditPageJumpDialog extends StatefulWidget {
  const _AuditPageJumpDialog({required this.current, required this.total});
  final int current;
  final int total;
  @override
  State<_AuditPageJumpDialog> createState() => _AuditPageJumpDialogState();
}

class _AuditPageJumpDialogState extends State<_AuditPageJumpDialog> {
  late final input = TextEditingController(text: '${widget.current}');
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, int.parse(input.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('跳转页码'),
    content: SizedBox(
      width: 240,
      child: Form(
        key: form,
        child: TextFormField(
          key: const ValueKey('audit-page-jump-input'),
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: '页码（1–${widget.total}）'),
          validator: (value) {
            final n = int.tryParse(value?.trim() ?? '');
            return n == null || n < 1 || n > widget.total
                ? '请输入 1–${widget.total} 的整数页码'
                : null;
          },
          onFieldSubmitted: (_) => submit(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: submit, child: const Text('跳转')),
    ],
  );
}
