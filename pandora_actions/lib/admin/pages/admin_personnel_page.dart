import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/personnel/employee_contract_controller.dart';
import '../features/personnel/contract_file_picker.dart';
import '../features/personnel/employee_contract_repository.dart';
import '../features/personnel/personnel_admission.dart';
import '../features/personnel/personnel_form_controller.dart';
import '../features/personnel/personnel_list_controller.dart';
import '../features/personnel/personnel_leave_scope.dart';
import '../features/personnel/personnel_models.dart';
import '../features/personnel/personnel_repository.dart';
import '../features/personnel/widgets/personnel_credential_dialog.dart';
import '../features/personnel/widgets/employee_contract_pane.dart';
import '../features/personnel/widgets/personnel_detail_pane.dart';
import '../features/personnel/widgets/personnel_form_dialog.dart';
import '../features/personnel/widgets/personnel_list_view.dart';
import '../features/organization/organization_repository.dart';

/// Optional integration supplied by the contract feature when it is available.
typedef PersonnelContractsPaneBuilder = Widget Function(
  BuildContext context,
  String userId,
  VoidCallback onBack,
);

/// 离开新建合同草稿时的三种决策。
enum _ContractsLeaveChoice { save, discard, cancel }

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
/// 详情以右侧常驻窗格呈现，不新增路由（`frontend--admin-shell` 的规格路由清单只含 `/personnel`）。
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
    this.contractsPaneBuilder,
    this.contractFilePicker,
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

  final PersonnelContractsPaneBuilder? contractsPaneBuilder;

  /// 合同 PDF 选择器（生产环境接平台文件选择器；测试可注入替身）。
  final Future<EmployeeContractFilePick?> Function()? contractFilePicker;

  @override
  State<AdminPersonnelPage> createState() => _AdminPersonnelPageState();
}

class _AdminPersonnelPageState extends State<AdminPersonnelPage>
    with RouteAware {
  /// 低于该可用高度时，页头与列表改为整页纵向滚动，避免页头把列表和
  /// 分页页脚压到不可见；1600×900 等常规桌面高度不会触发。
  static const double _compactHeightBreakpoint = 480;

  /// 整页滚动时给列表保留的最小内容高度，列表继续在自己的区域内分页滚动。
  static const double _scrollContentMinHeight = 560;

  late PersonnelListController _controller;
  late EmployeeContractController _contractController;
  late EmployeeContractReminderController _reminderController;
  final TextEditingController _keywordController = TextEditingController();
  bool _openingForm = false;
  String? _selectedUserId;
  bool _showContracts = false;
  Personnel? _contractEmployee;
  bool _narrowDetailVisible = false;
  GlobalKey<PersonnelDetailPaneState> _detailKey =
      GlobalKey<PersonnelDetailPaneState>();
  bool _reportedAdmissionDenied = false;
  PersonnelLeaveGuard? _leaveGuard;
  PageRoute<dynamic>? _observedRoute;
  String? _keywordError;

  /// 上次同步提醒时的列表查询；变化即视为全新人员集合。
  PersonnelQuery? _lastReminderQuery;

  /// 上次观察的人员列表阶段：loading → ready 表示一次正常页面刷新，
  /// 需要重新核对服务端业务日（不启动定时器）。
  AsyncPhase? _lastPersonnelPhase;

  /// 双向失权联动的防循环标志。
  bool _revokingContracts = false;

  PersonnelAccess get _access => PersonnelAccess.forOperator(
    widget.viewer ?? const PersonnelOperator.unknown(),
  );

  @override
  void initState() {
    super.initState();
    _selectedUserId = widget.initialUserId;
    _narrowDetailVisible = widget.initialUserId != null;
    _contractController = EmployeeContractController(
      repository: widget.contractRepository,
    );
    _contractController.addListener(_handleContractControllerChanged);
    _reminderController = _createReminderController();
    _controller = _createController();
    _controller.setVisible(true);
    _controller.addListener(_handleControllerChanged);
    _lastReminderQuery = _controller.query;
    _controller.loadInitialIfNeeded();
  }

  @override
  void didUpdateWidget(AdminPersonnelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.viewer != widget.viewer ||
        oldWidget.pageSize != widget.pageSize ||
        oldWidget.organizationRepository != widget.organizationRepository ||
        oldWidget.contractRepository != widget.contractRepository) {
      if (oldWidget.viewer != widget.viewer ||
          oldWidget.repository != widget.repository) {
        _leaveGuard?.clear();
      }
      _controller.removeListener(_handleControllerChanged);
      _controller.dispose();
      _controller = _createController();
      _controller.setVisible(true);
      _controller.addListener(_handleControllerChanged);
      _reportedAdmissionDenied = false;
      _selectedUserId = widget.initialUserId;
      _showContracts = false;
      _contractEmployee = null;
      _detailKey = GlobalKey<PersonnelDetailPaneState>();
      _contractController.removeListener(_handleContractControllerChanged);
      _contractController.dispose();
      _contractController = EmployeeContractController(
        repository: widget.contractRepository,
      );
      _contractController.addListener(_handleContractControllerChanged);
      _reminderController.removeListener(_handleReminderChanged);
      _reminderController.dispose();
      _reminderController = _createReminderController();
      _lastReminderQuery = _controller.query;
      _lastPersonnelPhase = null;
      _controller.loadInitialIfNeeded();
    } else if (oldWidget.initialUserId != widget.initialUserId) {
      unawaited(_selectUser(widget.initialUserId));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final guard = PersonnelLeaveScope.maybeOf(context);
    if (_leaveGuard != guard) {
      _leaveGuard?.routeObserver.unsubscribe(this);
      _observedRoute = null;
      _leaveGuard?.unregister(this);
      _leaveGuard = guard;
      if (guard != null) {
        _selectedUserId =
            widget.initialUserId ?? guard.selectedUserId ?? _selectedUserId;
        final saved = guard.query;
        if (saved != null) {
          _keywordController.text = saved.keyword;
          unawaited(_controller.applyQuery(saved));
        }
      }
      guard?.register(this, () async {
        if (_showContracts && _contractController.hasUnsavedDraft) {
          return _confirmContractsLeave();
        }
        return _detailKey.currentState?.mayLeave() ?? Future.value(true);
      });
    }
    final route = ModalRoute.of(context);
    if (guard != null && route is PageRoute && route != _observedRoute) {
      guard.routeObserver.unsubscribe(this);
      _observedRoute = route;
      guard.routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    unawaited(_detailKey.currentState?.onRouteReturned() ?? Future.value());
  }

  @override
  void dispose() {
    _leaveGuard?.routeObserver.unsubscribe(this);
    _leaveGuard?.unregister(this);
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
  /// 查询条件变化时重置提醒缓存；人员集合变化时按新增 id 增量同步提醒。
  void _handleControllerChanged() {
    if (!mounted) return;
    if (_selectedUserId == null && _controller.items.isNotEmpty) {
      setState(() => _selectedUserId = _controller.items.first.id);
    }
    if (_leaveGuard?.owns(this) == true) {
      _leaveGuard!.query = _controller.query;
      _leaveGuard!.selectedUserId = _selectedUserId;
    }
    // 查询条件/会话变化会得到全新的人员集合：作废旧提醒代数，全量重查。
    if (_lastReminderQuery != _controller.query) {
      _lastReminderQuery = _controller.query;
      _reminderController.reset();
    }
    // 一次完整的加载/刷新（loading → ready）主动核对服务端业务日：
    // 已查过全部 id 时仍用第一批探针拿新 asOfDate，跨日自动补齐旧行。
    final AsyncPhase phase = _controller.phase;
    final bool refreshed =
        _lastPersonnelPhase != AsyncPhase.ready && phase == AsyncPhase.ready;
    if (refreshed && _showContracts) {
      // 列表投影不含完整身份信息，刷新后等待重新进入详情获取快照。
      _contractEmployee = null;
    }
    _lastPersonnelPhase = phase;
    _syncReminders(verify: refreshed);
    if (_reportedAdmissionDenied) return;
    final bool reported = reportPersonnelAdmissionDenied(
      context,
      _controller.failure,
    );
    if (reported) _reportedAdmissionDenied = true;
  }

  /// 合同控制器失权时联动清空到期提醒；其余变化同步提醒批次。
  void _handleContractControllerChanged() {
    if (!mounted || _revokingContracts) return;
    if (_contractController.phase == AsyncPhase.denied) {
      _reminderController.handleRevocation();
    }
  }

  void _handleReminderChanged() {
    if (mounted) setState(() {});
  }

  /// 提醒请求自身失权：清合同内容、附件入口、草稿与凭据，作废在途响应。
  /// 合同控制器的 denied 通知会再次回到页面，由防循环标志与提醒控制器
  /// 的幂等 handleRevocation 收敛；普通网络失败不触发。
  void _revokeContractsFromReminder() {
    if (!mounted || _revokingContracts) return;
    _revokingContracts = true;
    _contractController.revokeContent();
    _revokingContracts = false;
  }

  EmployeeContractReminderController _createReminderController() {
    final EmployeeContractReminderController controller =
        EmployeeContractReminderController(
          repository: widget.contractRepository,
          canManageContracts: _access.canManageOthers,
          onRevoked: _revokeContractsFromReminder,
        );
    controller.addListener(_handleReminderChanged);
    return controller;
  }

  /// 把当前可见员工交给提醒控制器；管理员与创始人不展示合同状态，不进入
  /// 提醒请求。已查过的 id 不重发，正常刷新时由控制器用第一批探针核对业务日。
  void _syncReminders({bool verify = false}) {
    final List<String> ids = <String>[
      for (final Personnel person in _controller.rootPersonnel)
        if (!person.isRoot) person.id,
      for (final Personnel person in _controller.items)
        if (!person.isRoot) person.id,
    ];
    if (ids.isEmpty) return;
    unawaited(_reminderController.syncVisible(ids, verify: verify));
  }

  bool _isRootUser(String userId) {
    for (final Personnel person in _controller.rootPersonnel) {
      if (person.id == userId) return person.isRoot;
    }
    for (final Personnel person in _controller.items) {
      if (person.id == userId) return person.isRoot;
    }
    return false;
  }

  /// 所有成功创建/停用路径共用：作废旧提醒批次并重查该员工。
  void _refreshContractsReminder(String userId) {
    _reminderController.refreshUser(userId);
  }

  PersonnelListController _createController() => PersonnelListController(
    repository: widget.repository,
    access: _access,
    pageSize: widget.pageSize,
  );

  Future<void> _applyKeyword() async {
    final keyword = _keywordController.text.trim();
    setState(
      () => _keywordError = keyword.runes.length > 128 ? '最多 128 个字符' : null,
    );
    if (_keywordError != null) return;
    await _controller.applyQuery(_controller.query.copyWith(keyword: keyword));
  }

  Future<void> _openCreate() async {
    if (_openingForm || !_controller.canManageOthers) return;
    setState(() => _openingForm = true);
    final PersonnelFormController form = PersonnelFormController(
      repository: widget.repository,
      access: _access,
      contractRepository: widget.contractRepository,
    );
    try {
      final PersonnelFormResult? result = await showPersonnelFormDialog(
        context,
        controller: form,
        onPickPdf: widget.contractFilePicker,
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

  Future<void> _openDetail(Personnel person) => _selectUser(person.id);

  Future<void> _selectUser(String? userId) async {
    if (userId == null || userId.isEmpty) return;
    if (userId == _selectedUserId) {
      if (!_narrowDetailVisible) setState(() => _narrowDetailVisible = true);
      return;
    }
    if (!await (_detailKey.currentState?.mayLeave() ?? Future.value(true)) ||
        !mounted) {
      return;
    }
    // 合同窗格开着且有未保存草稿时，同样先决策（保存/放弃/取消）再切换。
    if (_showContracts && _contractController.hasUnsavedDraft) {
      final bool leave = await _confirmContractsLeave();
      if (!leave || !mounted) return;
    }
    setState(() {
      _selectedUserId = userId;
      _narrowDetailVisible = true;
      _showContracts = false;
      _contractEmployee = null;
      _detailKey = GlobalKey<PersonnelDetailPaneState>();
    });
    if (_leaveGuard?.owns(this) == true) _leaveGuard!.selectedUserId = userId;
  }

  Future<void> _returnToPersonnelList() async {
    if (_showContracts && _contractController.hasUnsavedDraft) {
      if (!await _confirmContractsLeave() || !mounted) return;
    } else if (!await (_detailKey.currentState?.mayLeave() ??
            Future.value(true)) ||
        !mounted) {
      return;
    }
    setState(() {
      _showContracts = false;
      _contractEmployee = null;
      _narrowDetailVisible = false;
    });
  }

  /// #110 的右栏合同插槽：外部注入优先；否则在管理员资格下用页面持有的
  /// 合同控制器原位构造窗格（保持同一端口与离开保护，不另建弹窗）。
  Widget _buildContractsPane(
    BuildContext context,
    String userId,
    VoidCallback onBack,
  ) {
    return EmployeeContractPane(
      controller: _contractController,
      userId: userId,
      employeeName: _personName(userId),
      employee: _contractEmployee?.id == userId ? _contractEmployee : null,
      onBack: onBack,
      onPickPdf: widget.contractFilePicker,
      onDisableSelected: _confirmDisableContract,
      onCreated: () async {
        // 写成功后作废旧提醒批次并重查该员工，保证行级天数是服务端业务日事实。
        _refreshContractsReminder(userId);
      },
      onDisabled: () async {
        _refreshContractsReminder(userId);
      },
    );
  }

  /// 实际人员页的停用确认：不可逆操作先决策，取消不发起任何写请求。
  Future<bool> _confirmDisableContract() async {
    final text = AppTheme.text(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('停用这份劳动合同？', style: text.section),
        content: const Text('停用后不可恢复，合同与附件保留。'),
        actions: <Widget>[
          PaperButton(
            key: const Key('contracts-disable-cancel'),
            label: '取消',
            variant: PaperButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          PaperButton(
            key: const Key('contracts-disable-confirm'),
            label: '确认停用',
            variant: PaperButtonVariant.danger,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  String _personName(String userId) {
    for (final Personnel person in _controller.rootPersonnel) {
      if (person.id == userId) return person.name;
    }
    for (final Personnel person in _controller.items) {
      if (person.id == userId) return person.name;
    }
    return userId;
  }

  /// 有未保存草稿时先决策（保存/放弃/取消）再离开；取消或保存失败留在表单。
  Future<bool> _confirmContractsLeave() async {
    final text = AppTheme.text(context);
    final choice = await showDialog<_ContractsLeaveChoice>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('放弃未提交的合同草稿？', style: text.section),
        content: Text('当前新建合同尚未提交，离开将按所选方式处理。', style: text.body),
        actions: <Widget>[
          PaperButton(
            key: const Key('contracts-leave-cancel'),
            label: '继续编辑',
            variant: PaperButtonVariant.secondary,
            onPressed: () =>
                Navigator.of(dialogContext).pop(_ContractsLeaveChoice.cancel),
          ),
          PaperButton(
            key: const Key('contracts-leave-discard'),
            label: '放弃并离开',
            variant: PaperButtonVariant.secondary,
            onPressed: () =>
                Navigator.of(dialogContext).pop(_ContractsLeaveChoice.discard),
          ),
          PaperButton(
            key: const Key('contracts-leave-save'),
            label: '保存并离开',
            onPressed: () =>
                Navigator.of(dialogContext).pop(_ContractsLeaveChoice.save),
          ),
        ],
      ),
    );
    if (choice == _ContractsLeaveChoice.cancel || choice == null) return false;
    if (choice == _ContractsLeaveChoice.discard) {
      _contractController.discardDraft();
      return true;
    }
    // 切员工/路由离开时的「保存并离开」与表单、窗格共用写后刷新：
    // 保存成功后作废旧提醒批次并重查该员工，失败留在草稿不离开。
    final bool saved = await _contractController.submit();
    if (saved && mounted && _selectedUserId != null) {
      _refreshContractsReminder(_selectedUserId!);
    }
    return saved;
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
    // 合同右栏插槽：外部注入（#110 接缝）优先，否则由页面在管理员资格下
    // 用同一端口与控制器原位构造；非管理员不出现任何合同入口。
    final PersonnelContractsPaneBuilder? contractsPane =
        widget.contractsPaneBuilder ??
        (_access.canManageOthers ? _buildContractsPane : null);
    final bool selectedIsRoot =
        _selectedUserId != null && _isRootUser(_selectedUserId!);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final narrow = constraints.maxWidth < 840;
        final list = PaperCard(
          outerBorder: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            children: [
              if (AppTheme.colors(context).isAdminLight)
                Row(
                  children: [
                    EditorialIcon(
                      EditorialGlyph.people,
                      color: AppTheme.colors(context).violetMark,
                    ),
                    const SizedBox(width: 8),
                    Text('人员列表', style: AppTheme.text(context).section),
                  ],
                ),
              PersonnelRootSection(
                controller: _controller,
                onOpenDetail: _openDetail,
                reminderController: _reminderController,
              ),
              _buildToolbar(context),
              if (_reminderController.failure != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '合同到期信息暂不可用',
                          key: const Key('contract-reminder-failure'),
                          style: AppTheme.text(context).dense,
                        ),
                      ),
                      PaperButton(
                        key: const Key('contract-reminder-retry'),
                        label: '重试',
                        variant: PaperButtonVariant.secondary,
                        onPressed: () => unawaited(_reminderController.retry()),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: PullToRefresh(
                  backgroundColor: AppTheme.colors(context).isAdminLight
                      ? AppTheme.colors(context).surface
                      : null,
                  onRefresh: _controller.refresh,
                  child: Column(
                    children: [
                      PersonnelTableHeader(
                        controller: _controller,
                        showContractStatus: _access.canManageOthers,
                      ),
                      Divider(height: 8, color: AppTheme.colors(context).rule),
                      Expanded(child: _buildContent(context)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
        final detail = PaperCard(
          outerBorder: true,
          padding: EdgeInsets.zero,
          child: _selectedUserId == null
              ? const Center(child: Text('请选择人员查看资料'))
              : _showContracts && contractsPane != null && !selectedIsRoot
              ? contractsPane(
                  context,
                  _selectedUserId!,
                  () => setState(() {
                    _showContracts = false;
                    _contractEmployee = null;
                  }),
                )
              : PersonnelDetailPane(
                  key: _detailKey,
                  userId: _selectedUserId!,
                  repository: widget.repository,
                  access: _access,
                  organizationRepository: widget.organizationRepository,
                  onOpenOrganization: widget.onOpenOrganization,
                  onOpenContracts: contractsPane == null || selectedIsRoot
                      ? null
                      : () => setState(() {
                          _contractEmployee =
                              _detailKey.currentState?.personnel;
                          _showContracts = true;
                        }),
                  onChanged: _controller.refresh,
                ),
        );
        if (narrow) {
          final minListWidth = math.max(480.0 * scale, constraints.maxWidth);
          return IndexedStack(
            key: const Key('personnel-narrow-workspace'),
            index: _narrowDetailVisible ? 1 : 0,
            sizing: StackFit.expand,
            children: [
              SingleChildScrollView(
                key: const Key('personnel-workspace-horizontal'),
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: minListWidth,
                  height: constraints.maxHeight,
                  child: list,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PaperButton(
                    key: const Key('personnel-back-to-list'),
                    label: '返回人员列表',
                    variant: PaperButtonVariant.secondary,
                    onPressed: () => unawaited(_returnToPersonnelList()),
                  ),
                  Expanded(child: detail),
                ],
              ),
            ],
          );
        }
        final leftMinimum = 480.0 * scale;
        final rightMinimum = 360.0 * scale.clamp(1.0, 1.3);
        final width = math.max(
          leftMinimum + rightMinimum + AppSpace.adminWork,
          constraints.maxWidth,
        );
        final leftWidth = ((width - AppSpace.adminWork) * .58).clamp(
          leftMinimum,
          width - rightMinimum - AppSpace.adminWork,
        );
        return SingleChildScrollView(
          key: const Key('personnel-workspace-horizontal'),
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: leftWidth, child: list),
                const SizedBox(width: AppSpace.adminWork),
                Expanded(child: detail),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolbar(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: PaperTextField(
            key: const Key('personnel-search'),
            label: '搜索姓名、登录名或电话',
            controller: _keywordController,
            textInputAction: TextInputAction.search,
            onFieldSubmitted: (_) => _applyKeyword(),
            errorText: _keywordError,
          ),
        ),
        PaperIconButton(
          glyph: PaperGlyph.search,
          semanticLabel: '搜索人员',
          tooltip: '搜索',
          onPressed: _applyKeyword,
        ),
        if (_controller.total != null)
          Text('共 ${_controller.total} 条', style: AppTheme.text(context).dense),
        if (_controller.canManageOthers)
          PaperIconButton(
            key: const Key('personnel-create'),
            glyph: PaperGlyph.plus,
            semanticLabel: '新建人员',
            tooltip: '新建人员',
            onPressed: _openingForm ? null : () => unawaited(_openCreate()),
          ),
      ],
    ),
  );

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
        return empty;
      case AsyncPhase.ready:
        return PersonnelListView(
          controller: controller,
          onOpenDetail: _openDetail,
          selectedUserId: _selectedUserId,
          reminderController: _reminderController,
        );
    }
  }
}
