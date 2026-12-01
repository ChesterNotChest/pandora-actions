import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/personnel/employee_contract_controller.dart';
import '../features/personnel/employee_contract_repository.dart';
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
import '../features/organization/organization_repository.dart';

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
    this.organizationRepository,
    this.contractRepository = const UnavailableEmployeeContractRepository(),
    this.initialUserId,
    this.onOpenOrganization,
  });

  /// 人员数据端口；默认未连接真实后端。
  final AdminPersonnelRepository repository;

  /// 当前操作者（职位事实）；`null` 表示身份未知。
  final PersonnelOperator? viewer;

  /// 每页条数。
  final int pageSize;

  /// 组织关系端口：用于人员详情的部门/团队归属读取；未注入时不显示归属区域。
  final OrganizationRepository? organizationRepository;

  /// 员工劳动合同端口；未注入时详情保留显式失败默认实现，不伪造数据。
  final EmployeeContractRepository contractRepository;

  /// 外部携带的用户标识：首屏直接打开该人员详情，而不是列表首行。
  final String? initialUserId;

  /// 从人员归属进入组织页；返回后详情与列表由本页重新读取。
  final OpenOrganizationForPersonnel? onOpenOrganization;

  @override
  State<AdminPersonnelPage> createState() => _AdminPersonnelPageState();
}

class _AdminPersonnelPageState extends State<AdminPersonnelPage> {
  /// 低于该可用高度时，页头与列表改为整页纵向滚动，避免页头把列表和
  /// 分页页脚压到不可见；1600×900 等常规桌面高度不会触发。
  static const double _compactHeightBreakpoint = 480;

  /// 整页滚动时给列表保留的最小内容高度，列表继续在自己的区域内分页滚动。
  static const double _scrollContentMinHeight = 560;

  /// 工具栏单行排布所需的最小内容宽度；窄于该值时搜索框独占一行。
  /// 1024×768 的工作区内容宽约 660，仍保持单行（与既有参考一致）；
  /// 960 及以下窗口才拆成两行。
  static const double _toolbarRowMinWidth = 640;

  late PersonnelListController _controller;
  late EmployeeContractController _contractController;
  late EmployeeContractReminderController _reminderController;
  final TextEditingController _keywordController = TextEditingController();
  bool _openingForm = false;
  bool _openingDetail = false;
  bool _reportedAdmissionDenied = false;
  bool _initialDetailOpened = false;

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
    _scheduleInitialDetail();
    _contractController = EmployeeContractController(
      repository: widget.contractRepository,
    );
    _reminderController = _createReminderController();
  }

  @override
  void didUpdateWidget(AdminPersonnelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.viewer != widget.viewer ||
        oldWidget.pageSize != widget.pageSize ||
        oldWidget.organizationRepository != widget.organizationRepository ||
        oldWidget.contractRepository != widget.contractRepository) {
      _controller.removeListener(_handleControllerChanged);
      _controller.dispose();
      _controller = _createController();
      _controller.setVisible(true);
      _controller.addListener(_handleControllerChanged);
      _reportedAdmissionDenied = false;
      _initialDetailOpened = false;
      _controller.loadInitialIfNeeded();
      _scheduleInitialDetail();
      _contractController.dispose();
      _contractController = EmployeeContractController(
        repository: widget.contractRepository,
      );
      _reminderController.removeListener(_handleReminderChanged);
      _reminderController.dispose();
      _reminderController = _createReminderController();
    } else if (oldWidget.initialUserId != widget.initialUserId) {
      _initialDetailOpened = false;
      _scheduleInitialDetail();
    }
  }

  void _scheduleInitialDetail() {
    if (widget.initialUserId == null || _initialDetailOpened) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _initialDetailOpened) return;
      final userId = widget.initialUserId;
      if (userId == null || userId.trim().isEmpty) return;
      _initialDetailOpened = true;
      unawaited(_openDetailById(userId));
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    _controller.setVisible(false);
    _controller.dispose();
    _contractController.dispose();
    _reminderController.removeListener(_handleReminderChanged);
    _reminderController.dispose();
    _keywordController.dispose();
    super.dispose();
  }

  /// 服务端判定当前职位不再具备管理端准入时上报外壳（只上报一次）；
  /// 普通业务 `FORBIDDEN` 不上报，避免误退出管理端。
  /// 无论准入上报与否，都同步一次合同到期提醒批次。
  void _handleControllerChanged() {
    if (mounted) _syncReminders();
    if (!mounted || _reportedAdmissionDenied) return;
    final bool reported = reportPersonnelAdmissionDenied(
      context,
      _controller.failure,
    );
    if (reported) _reportedAdmissionDenied = true;
  }

  void _handleReminderChanged() {
    if (mounted) setState(() {});
  }

  EmployeeContractReminderController _createReminderController() {
    final EmployeeContractReminderController controller =
        EmployeeContractReminderController(
          repository: widget.contractRepository,
          canManageContracts: _access.canManageOthers,
        );
    controller.addListener(_handleReminderChanged);
    return controller;
  }

  /// 把当前可见人员（含顶层管理员）交给提醒控制器；同批已成功时自动跳过。
  void _syncReminders() {
    final List<String> ids = <String>[
      for (final Personnel person in _controller.rootPersonnel) person.id,
      for (final Personnel person in _controller.items) person.id,
    ];
    if (ids.isEmpty) return;
    unawaited(_reminderController.applyUserIds(ids));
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
      await _offerContinueAssignment(result.personnel);
      if (!mounted) return;
      await _controller.refresh();
    } finally {
      form.dispose();
      if (mounted) setState(() => _openingForm = false);
    }
  }

  /// 新增后继续分配归属：凭据已交付后再询问，取消不影响已创建的人员记录。
  ///
  /// 分配入口按新人员职位收敛：管理员/创始人不可纳入组织，不提供继续分配；
  /// 部门老总只提供部门入口；团队长与员工可进入部门后再加入团队。
  Future<void> _offerContinueAssignment(Personnel created) async {
    final handler = widget.onOpenOrganization;
    if (handler == null) return;
    final PositionName position = created.position;
    if (position == PositionName.admin || position == PositionName.founder) {
      return;
    }
    final bool departmentOnly = position == PositionName.departmentHead;
    final bool? continueAssignment = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        final text = AppTheme.text(context);
        return AlertDialog(
          title: Text(
            departmentOnly ? '继续分配部门？' : '继续分配部门与团队？',
            style: text.section,
          ),
          content: SizedBox(
            width: 420,
            child: Text(
              departmentOnly
                  ? '「${created.name}」已创建。现在可以前往组织架构，把该人员加入部门；'
                        '也可以稍后从人员详情进入。'
                  : '「${created.name}」已创建。现在可以前往组织架构，把该人员加入部门；'
                        '加入部门后才能继续加入该部门下的团队。也可以稍后从人员详情进入。',
              style: text.body,
            ),
          ),
          actions: <Widget>[
            PaperButton(
              key: const Key('personnel-assignment-later'),
              label: '稍后分配',
              variant: PaperButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            PaperButton(
              key: const Key('personnel-assignment-continue'),
              label: '继续分配',
              icon: PaperGlyph.plus,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );
    if (continueAssignment != true || !mounted) return;
    await handler(userId: created.id);
    if (!mounted) return;
    await _controller.refresh();
  }

  Future<void> _openDetail(Personnel person) => _openDetailById(person.id);

  Future<void> _openDetailById(String userId) async {
    // 打开浮层期间忽略重复触发（浮层出现前后的短窗口内，行内按钮仍在命中范围内）。
    if (_openingDetail) return;
    _openingDetail = true;
    try {
      // 浮层请求进入组织页时先关闭自己，避免 GoRouter 目标页被旧弹层挡住；
      // 从组织页返回后再重新打开同一人员详情，完成刷新闭环。
      while (mounted) {
        if (!mounted) break;
        final PersonnelDetailController detail = PersonnelDetailController(
          repository: widget.repository,
          access: _access,
        );
        // 合同控制器只在管理员资格下交给详情；非管理员拿不到端口，
        // 详情不渲染合同入口也不发起任何合同请求。
        final EmployeeContractController? contracts = _access.canManageOthers
            ? _contractController
            : null;
        PersonnelOrganizationTarget? target;
        try {
          target = await showPersonnelDetailDialog(
            context,
            userId: userId,
            controller: detail,
            repository: widget.repository,
            access: _access,
            organizationRepository: widget.organizationRepository,
            canOpenOrganization: widget.onOpenOrganization != null,
            contractController: contracts,
            onChanged: () async {
              if (mounted) await _controller.refresh();
            },
            onContractChanged: () async {
              // 合同创建或停用后，该员工的到期提醒立即失效，
              // 下次批次同步时重新拉取。
              if (mounted) _reminderController.invalidateUser(userId);
            },
          );
        } finally {
          detail.dispose();
        }
        if (!mounted || target == null) break;
        final handler = widget.onOpenOrganization;
        if (handler == null) break;
        await handler(
          userId: userId,
          departmentId: target.departmentId,
          teamId: target.teamId,
        );
        if (!mounted) break;
        await _controller.refresh();
      }
    } finally {
      _openingDetail = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    // 工作区边距（24）与浮层边界由外壳 `AdminWorkArea` 统一提供：本页只铺自己的
    // 纸面底色，**不再加第二层外层边距**（与 frontend--admin-goal 等页面一致）。
    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          _controller,
          _reminderController,
        ]),
        builder: (BuildContext context, Widget? child) {
          final Widget page = _buildPageContent(context, text);
          return LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // 矮窗口（例如 1080p 系统缩放到 200%，或 960×540 工作区）里，
              // 页头 + 分页页脚会比可用高度还高。此时让整页纵向滚动，并给
              // 列表保留一个可浏览的最小高度；不压缩字号、不裁切页脚。
              final bool needsPageScroll =
                  constraints.maxHeight.isFinite &&
                  constraints.maxHeight < _compactHeightBreakpoint;
              if (!needsPageScroll) return page;
              return SingleChildScrollView(
                key: const Key('personnel-page-scroll'),
                child: SizedBox(
                  height: math.max(
                    _scrollContentMinHeight,
                    constraints.maxHeight,
                  ),
                  child: page,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPageContent(BuildContext context, AppTextStyles text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaperCard(
          outerBorder: true,
          color: AppTheme.colors(context).sky,
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          child: Column(
            children: <Widget>[
              _buildHeader(context, text),
              _buildToolbar(context),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: PullToRefresh(
            onRefresh: _controller.refresh,
            child: PaperCard(
              outerBorder: true,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: _buildContent(context),
            ),
          ),
        ),
      ],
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
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[Text(subtitle, style: text.dense)],
            ),
          ),
          if (_controller.canManageOthers)
            SizedBox(
              width: 124,
              child: PaperButton(
                expand: true,
                label: '新建人员',
                height: 36,
                icon: PaperGlyph.plus,
                // 这里不把「等待浮层」的 Future 交给按钮：否则按钮会在浮层整个生命周期里
                // 停在进行中动画（用户看到永久转圈，测试也无法收敛）。防重由 _openingForm 负责。
                onPressed: _openingForm ? null : () => unawaited(_openCreate()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final Widget search = PaperTextField(
      key: const Key('personnel-search'),
      label: '搜索人员',
      hintText: '姓名、登录名或电话',
      controller: _keywordController,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: (String value) => _applyKeyword(),
    );
    final Widget status = PaperDropdownField<PersonnelStatusFilter>(
      key: const Key('personnel-status-filter'),
      label: '状态',
      value: _controller.query.status,
      items: <PaperDropdownItem<PersonnelStatusFilter>>[
        for (final PersonnelStatusFilter filter in PersonnelStatusFilter.values)
          PaperDropdownItem<PersonnelStatusFilter>(
            value: filter,
            label: filter.label,
          ),
      ],
      onChanged: _applyStatus,
    );
    final Widget searchButton = SizedBox(
      width: 124,
      child: PaperButton(
        expand: true,
        label: '搜索',
        icon: PaperGlyph.search,
        variant: PaperButtonVariant.secondary,
        height: 48,
        onPressed: _applyKeyword,
      ),
    );
    final PaperButton? clearButton = _controller.query.hasFilters
        ? PaperButton(
            label: '清除筛选',
            variant: PaperButtonVariant.secondary,
            height: 48,
            onPressed: _clearFilters,
          )
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double textScale = MediaQuery.textScalerOf(context).scale(1);
          // 窄工具栏不再把搜索、状态、按钮硬塞进一行：搜索独占一行，
          // 筛选项与动作在下一行换行排列。页面本身在矮视口下已可滚动。
          if (constraints.maxWidth < _toolbarRowMinWidth) {
            final double statusWidth =
                160 * textScale.clamp(1.0, 1.6).toDouble();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                search,
                const SizedBox(height: AppSpace.xs),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: <Widget>[
                    SizedBox(width: statusWidth, child: status),
                    searchButton,
                    ?clearButton,
                  ],
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(child: search),
              const SizedBox(width: AppSpace.sm),
              SizedBox(width: 160, child: status),
              const SizedBox(width: AppSpace.sm),
              searchButton,
              if (clearButton != null) ...<Widget>[
                const SizedBox(width: AppSpace.sm),
                clearButton,
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final PersonnelListController controller = _controller;

    switch (controller.phase) {
      case AsyncPhase.loading:
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在加载人员列表',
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
          errorTitle: '人员列表加载失败',
          errorMessage: controller.errorMessage,
          onRetry: controller.retry,
          onRefreshSemanticsAction: controller.refresh,
        );
      case AsyncPhase.empty:
        final empty = AsyncRegion(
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
        if (controller.rootPersonnel.isEmpty &&
            controller.rootFailure == null) {
          return empty;
        }
        return ListView(
          children: [
            PersonnelRootSection(
              controller: controller,
              onOpenDetail: _openDetail,
              reminderController: _reminderController,
            ),
            SizedBox(height: 280, child: empty),
          ],
        );
      case AsyncPhase.ready:
        return PersonnelListView(
          controller: controller,
          onOpenDetail: _openDetail,
          reminderController: _reminderController,
        );
    }
  }
}
