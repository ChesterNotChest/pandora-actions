import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/personnel/personnel_admission.dart';
import '../features/personnel/personnel_detail_controller.dart';
import '../features/personnel/personnel_form_controller.dart';
import '../features/personnel/personnel_list_controller.dart';
import '../features/personnel/personnel_models.dart';
import '../features/personnel/personnel_repository.dart';
import '../features/personnel/widgets/personnel_credential_dialog.dart';
import '../features/personnel/widgets/personnel_detail_dialog.dart';
import '../features/personnel/widgets/personnel_form_dialog.dart';
import '../features/personnel/widgets/personnel_list_view.dart';

/// 管理端人员管理页（路由 `/personnel`）。
///
/// 覆盖 `frontend--admin-personnel` 的全部 Requirement：
/// - 列表形态呈现人员，含在职 / 已离职状态与分页；
/// - 完整生命周期：录入、变更资料、离职（`DISABLED`，记录保留）；
/// - 重置他人密码是**独立授权动作**：入口独立、系统生成、一次性交付，
///   资料编辑表单内没有新密码字段，列表与详情此后不回显；
/// - 增删改与重置只对管理员可见并执行，非管理员对他人资料只读；
///   页面不代替服务端授权，拒绝结果不枚举无权对象。
///
/// 依赖注入（统一入口约定）：
/// - 主类可 `const` 构造；`repository` 可选注入，默认
///   [UnavailableAdminPersonnelRepository] **显式失败**；生产入口注入真实适配器，
///   独立控件未注入时不猜端点、不造演示数据、不把空结果当成功；
/// - `viewer` 为会话提供的操作者职位事实（来自 `core/auth`，尚未发布）；
///   未注入即视为身份未知 → 不提供任何写动作入口，读取失败如实呈现。
///
/// 详情以页内浮层呈现，不新增路由（`frontend--admin-shell` 的规格路由清单只含 `/personnel`）。
class AdminPersonnelPage extends StatefulWidget {
  const AdminPersonnelPage({
    super.key,
    this.repository = const UnavailableAdminPersonnelRepository(),
    this.viewer,
    this.pageSize = PersonnelListController.defaultPageSize,
  });

  /// 人员数据端口；默认未连接真实后端。
  final AdminPersonnelRepository repository;

  /// 当前操作者（职位事实）；`null` 表示身份未知。
  final PersonnelOperator? viewer;

  /// 每页条数。
  final int pageSize;

  @override
  State<AdminPersonnelPage> createState() => _AdminPersonnelPageState();
}

class _AdminPersonnelPageState extends State<AdminPersonnelPage> {
  late PersonnelListController _controller;
  final TextEditingController _keywordController = TextEditingController();
  bool _openingForm = false;
  bool _openingDetail = false;
  bool _reportedAdmissionDenied = false;

  PersonnelAccess get _access => PersonnelAccess.forOperator(
    widget.viewer ?? const PersonnelOperator.unknown(),
  );

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    _controller.setVisible(true);
    _controller.addListener(_handleControllerChanged);
    _controller.loadInitialIfNeeded();
  }

  @override
  void didUpdateWidget(AdminPersonnelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.viewer != widget.viewer ||
        oldWidget.pageSize != widget.pageSize) {
      _controller.removeListener(_handleControllerChanged);
      _controller.dispose();
      _controller = _createController();
      _controller.setVisible(true);
      _controller.addListener(_handleControllerChanged);
      _reportedAdmissionDenied = false;
      _controller.loadInitialIfNeeded();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    _controller.setVisible(false);
    _controller.dispose();
    _keywordController.dispose();
    super.dispose();
  }

  /// 服务端判定当前职位不再具备管理端准入时上报外壳（只上报一次）；
  /// 普通业务 `FORBIDDEN` 不上报，避免误退出管理端。
  void _handleControllerChanged() {
    if (!mounted || _reportedAdmissionDenied) return;
    final bool reported = reportPersonnelAdmissionDenied(
      context,
      _controller.failure,
    );
    if (reported) _reportedAdmissionDenied = true;
  }

  PersonnelListController _createController() => PersonnelListController(
    repository: widget.repository,
    access: _access,
    pageSize: widget.pageSize,
  );

  Future<void> _applyKeyword() {
    return _controller.applyQuery(
      _controller.query.copyWith(keyword: _keywordController.text),
    );
  }

  Future<void> _applyStatus(PersonnelStatusFilter? value) async {
    if (value == null) return;
    await _controller.applyQuery(_controller.query.copyWith(status: value));
  }

  Future<void> _clearFilters() async {
    _keywordController.clear();
    await _controller.applyQuery(const PersonnelQuery());
  }

  Future<void> _openCreate() async {
    if (_openingForm || !_controller.canManageOthers) return;
    setState(() => _openingForm = true);
    final PersonnelFormController form = PersonnelFormController(
      repository: widget.repository,
      access: _access,
    );
    try {
      final PersonnelFormResult? result = await showPersonnelFormDialog(
        context,
        controller: form,
      );
      if (!mounted || result == null) return;

      // 初始密码只在这里交付一次；不写入列表、详情或任何缓存。
      final OneTimeCredential? credential = result.credential;
      if (credential != null) {
        await showPersonnelCredentialDialog(
          context,
          credential: credential,
          subjectLabel: result.personnel.name,
        );
        if (!mounted) return;
      }
      await _controller.refresh();
    } finally {
      form.dispose();
      if (mounted) setState(() => _openingForm = false);
    }
  }

  Future<void> _openDetail(Personnel person) async {
    // 打开浮层期间忽略重复触发（浮层出现前后的短窗口内，行内按钮仍在命中范围内）。
    if (_openingDetail) return;
    _openingDetail = true;
    final PersonnelDetailController detail = PersonnelDetailController(
      repository: widget.repository,
      access: _access,
    );
    try {
      await showPersonnelDetailDialog(
        context,
        userId: person.id,
        controller: detail,
        repository: widget.repository,
        access: _access,
        onChanged: () async {
          if (mounted) await _controller.refresh();
        },
      );
    } finally {
      detail.dispose();
      _openingDetail = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    // 工作区边距（24）与浮层边界由外壳 `AdminWorkArea` 统一提供：本页只铺自己的
    // 纸面底色，**不再加第二层外层边距**（与 frontend--admin-goal 等页面一致）。
    return Material(
      color: colors.paper,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHeader(context, text),
              _buildToolbar(context),
              Expanded(
                child: PullToRefresh(
                  onRefresh: _controller.refresh,
                  child: _buildContent(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppTextStyles text) {
    final int? total = _controller.total;
    final String subtitle;
    if (total == null) {
      subtitle = '人员列表';
    } else if (_controller.query.hasFilters) {
      subtitle = '筛选结果 $total 条';
    } else {
      subtitle = '共 $total 名人员';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('人员管理', style: text.pageTitle),
                const SizedBox(height: AppSpace.xxs),
                Text(subtitle, style: text.dense),
              ],
            ),
          ),
          if (_controller.canManageOthers)
            PaperButton(
              label: '新建人员',
              icon: PaperGlyph.plus,
              // 这里不把「等待浮层」的 Future 交给按钮：否则按钮会在浮层整个生命周期里
              // 停在进行中动画（用户看到永久转圈，测试也无法收敛）。防重由 _openingForm 负责。
              onPressed: _openingForm ? null : () => unawaited(_openCreate()),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: PaperTextField(
              key: const Key('personnel-search'),
              label: '搜索人员',
              hintText: '姓名、电话或用户编号',
              controller: _keywordController,
              textInputAction: TextInputAction.search,
              onFieldSubmitted: (String value) => _applyKeyword(),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          SizedBox(
            width: 160,
            child: PaperDropdownField<PersonnelStatusFilter>(
              key: const Key('personnel-status-filter'),
              label: '状态',
              value: _controller.query.status,
              items: <PaperDropdownItem<PersonnelStatusFilter>>[
                for (final PersonnelStatusFilter filter
                    in PersonnelStatusFilter.values)
                  PaperDropdownItem<PersonnelStatusFilter>(
                    value: filter,
                    label: filter.label,
                  ),
              ],
              onChanged: _applyStatus,
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.md),
            child: PaperButton(
              label: '搜索',
              icon: PaperGlyph.search,
              variant: PaperButtonVariant.secondary,
              height: 40,
              onPressed: _applyKeyword,
            ),
          ),
          if (_controller.query.hasFilters) ...<Widget>[
            const SizedBox(width: AppSpace.sm),
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.md),
              child: PaperButton(
                label: '清除筛选',
                variant: PaperButtonVariant.secondary,
                height: 40,
                onPressed: _clearFilters,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final PersonnelListController controller = _controller;

    switch (controller.phase) {
      case AsyncPhase.loading:
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在读取人员列表',
          minHeight: 240,
        );
      case AsyncPhase.denied:
        return AsyncRegion(
          phase: AsyncPhase.denied,
          deniedTitle: '没有查看人员资料的权限',
          deniedMessage: controller.errorMessage,
          onRefreshSemanticsAction: controller.refresh,
        );
      case AsyncPhase.failed:
        return AsyncRegion(
          phase: AsyncPhase.failed,
          errorTitle: '人员列表读取失败',
          errorMessage: controller.errorMessage,
          onRetry: controller.retry,
          onRefreshSemanticsAction: controller.refresh,
        );
      case AsyncPhase.empty:
        return AsyncRegion(
          phase: AsyncPhase.empty,
          emptyTitle: '还没有人员记录',
          emptyMessage: controller.query.hasFilters
              ? '当前筛选条件下没有匹配的人员。'
              : '录入第一名人员后，这里会以列表形式呈现。',
          emptyAction: controller.canManageOthers
              ? PaperButton(
                  label: '新建人员',
                  icon: PaperGlyph.plus,
                  onPressed: () => unawaited(_openCreate()),
                )
              : null,
          onRefreshSemanticsAction: controller.refresh,
        );
      case AsyncPhase.ready:
        return PersonnelListView(
          controller: controller,
          onOpenDetail: _openDetail,
        );
    }
  }
}
