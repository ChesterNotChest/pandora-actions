import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_admission.dart';
import '../personnel_affiliation_controller.dart';
import '../personnel_detail_controller.dart';
import '../employee_contract_controller.dart';
import '../personnel_form_controller.dart';
import '../personnel_models.dart';
import '../personnel_repository.dart';
import '../personnel_validation.dart';
import '../../organization/organization_models.dart';
import '../../organization/organization_repository.dart';
import 'employee_contract_pane.dart';
import 'personnel_confirm_dialog.dart';
import 'personnel_credential_dialog.dart';
import 'personnel_form_dialog.dart';
import 'personnel_status_chip.dart';

/// 从人员详情进入组织页的上下文；只带标识，不复制关系状态。
typedef OpenOrganizationForPersonnel = Future<void> Function({
  String? userId,
  String? departmentId,
  String? teamId,
});

/// 详情浮层请求的下一步组织导航。浮层先关闭，再由页面执行真实路由导航；
/// 这样 GoRouter 的目标页不会被仍打开的详情弹层挡住。
@immutable
class PersonnelOrganizationTarget {
  const PersonnelOrganizationTarget({this.departmentId, this.teamId});

  final String? departmentId;
  final String? teamId;
}

/// 详情标签列宽度：随系统字号放宽。
///
/// 「身份证号」是四个中文字，比「登录名」宽，因此按 72 起算：既避免 1.3 字号下
/// 标签与值贴在一起，也不让四字标签折行。
double _labelWidth(BuildContext context) =>
    72 * MediaQuery.textScalerOf(context).scale(1);

/// 打开人员详情。
///
/// 详情承载完整生命周期动作：变更资料、重置密码（独立授权动作）、离职
/// （`DISABLED`，记录保留）。非管理员在此只读 —— 不显示任何写动作入口，
/// 服务端仍按 `backend--role-permission` 独立拒绝。
///
/// 返回非 null 表示操作者要求进入组织维护；调用方必须先关闭本浮层、执行真实
/// 路由 push，再在返回后重新打开同一人员详情。
///
/// [controller] 由调用方创建与释放；一次性密码不在详情中留存或回显。
///
/// [contractController] 由调用方在管理员资格下创建与释放；为空时不提供
/// 劳动合同入口，也不发起任何合同请求。
Future<PersonnelOrganizationTarget?> showPersonnelDetailDialog(
  BuildContext context, {
  required String userId,
  required PersonnelDetailController controller,
  required AdminPersonnelRepository repository,
  required PersonnelAccess access,
  required Future<void> Function() onChanged,
  OrganizationRepository? organizationRepository,
  bool canOpenOrganization = false,
  EmployeeContractController? contractController,
  Future<void> Function()? onContractChanged,
}) {
  return showDialog<PersonnelOrganizationTarget>(
    context: context,
    builder: (BuildContext context) => _PersonnelDetailDialog(
      userId: userId,
      controller: controller,
      repository: repository,
      access: access,
      onChanged: onChanged,
      organizationRepository: organizationRepository,
      canOpenOrganization: canOpenOrganization,
      contractController: contractController,
      onContractChanged: onContractChanged,
    ),
  );
}

class _PersonnelDetailDialog extends StatefulWidget {
  const _PersonnelDetailDialog({
    required this.userId,
    required this.controller,
    required this.repository,
    required this.access,
    required this.onChanged,
    this.organizationRepository,
    this.canOpenOrganization = false,
    this.contractController,
    this.onContractChanged,
  });

  final String userId;
  final PersonnelDetailController controller;
  final AdminPersonnelRepository repository;
  final PersonnelAccess access;
  final Future<void> Function() onChanged;
  final OrganizationRepository? organizationRepository;
  final bool canOpenOrganization;
  final EmployeeContractController? contractController;

  /// 合同创建/停用成功后的行级提醒失效回调；由页面持有提醒控制器。
  final Future<void> Function()? onContractChanged;

  @override
  State<_PersonnelDetailDialog> createState() => _PersonnelDetailDialogState();
}

class _PersonnelDetailDialogState extends State<_PersonnelDetailDialog> {
  String? _message;
  bool _busy = false;
  bool _reportedAdmissionDenied = false;
  bool _showContracts = false;
  PersonnelAffiliationController? _affiliation;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    widget.controller.load(widget.userId);
    final organization = widget.organizationRepository;
    if (organization != null) {
      _affiliation = PersonnelAffiliationController(repository: organization);
      _affiliation!.addListener(_handleAffiliationChanged);
      unawaited(_affiliation!.load(widget.userId));
    }
  }

  /// 原位切换到合同管理；首次进入才加载，资料视图不发合同请求。
  void _enterContracts() {
    final contracts = widget.contractController;
    if (contracts == null || _showContracts) return;
    setState(() => _showContracts = true);
    unawaited(contracts.load(widget.userId));
  }

  /// 返回资料视图；有未提交草稿时先确认放弃。
  Future<void> _exitContracts() async {
    if (!_showContracts) return;
    if (_shouldGuardContracts) {
      final bool discard = await confirmPersonnelAction(
        context,
        title: '放弃未提交的合同？',
        message:
            '新建合同还没有提交。返回资料将放弃当前草稿与已上传的附件；'
            '历史合同不受影响。',
        confirmLabel: '放弃草稿',
        danger: true,
      );
      if (!discard || !mounted) return;
      widget.contractController?.clearFile();
    }
    if (mounted) setState(() => _showContracts = false);
  }

  /// 关闭详情；有未提交草稿时先确认放弃，再关闭浮层。
  Future<void> _requestClose() async {
    if (!_shouldGuardContracts) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final bool discard = await confirmPersonnelAction(
      context,
      title: '放弃未提交的合同？',
      message:
          '新建合同还没有提交。关闭将放弃当前草稿与已上传的附件；'
          '资料页与人员列表不受影响。',
      confirmLabel: '放弃草稿',
      danger: true,
    );
    if (!discard || !mounted) return;
    widget.contractController?.clearFile();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _affiliation?.removeListener(_handleAffiliationChanged);
    _affiliation?.dispose();
    super.dispose();
  }

  void _handleAffiliationChanged() {
    if (mounted) setState(() {});
  }

  /// 先关闭详情浮层，把导航交给页面；目标页因此不会被本浮层挡住。
  void _requestOrganization({String? departmentId, String? teamId}) {
    if (!widget.canOpenOrganization || _busy) return;
    Navigator.of(context).pop(
      PersonnelOrganizationTarget(departmentId: departmentId, teamId: teamId),
    );
  }

  /// 详情/写动作收到管理端准入拒绝时同样上报外壳（普通 FORBIDDEN 不上报）。
  void _handleControllerChanged() {
    if (!mounted || _reportedAdmissionDenied) return;
    final bool reported = reportPersonnelAdmissionDenied(
      context,
      widget.controller.failure,
    );
    if (reported) _reportedAdmissionDenied = true;
  }

  Future<void> _reinstate(Personnel person) async {
    if (_busy) return;
    final confirmed = await confirmPersonnelAction(
      context,
      title: '办理复职',
      message: '${person.name} 当前已离职。复职后恢复在职、归属清空并回到员工池；密码保持不变。',
      confirmLabel: '确认复职',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final ok = await widget.controller.reinstate();
      if (!mounted) return;
      setState(() => _message = ok ? '已复职，请前往组织页分配归属。' : null);
      if (ok) {
        await _affiliation?.retry();
        await widget.onChanged();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEdit(Personnel person) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final PersonnelFormController form = PersonnelFormController(
      repository: widget.repository,
      access: widget.access,
      editing: person,
    );
    var goOrganization = false;
    try {
      final PersonnelFormResult? result = await showPersonnelFormDialog(
        context,
        controller: form,
        onOpenOrganization: widget.canOpenOrganization && !person.isRoot
            ? () {
                goOrganization = true;
              }
            : null,
      );
      if (!mounted) return;
      if (goOrganization) {
        setState(() => _busy = false);
        _requestOrganization();
        return;
      }
      if (result == null) return;
      widget.controller.replace(result.personnel);
      setState(() => _message = '资料已保存。');
      await widget.onChanged();
    } finally {
      form.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword(Personnel person) async {
    if (_busy) return;
    final bool confirmed = await confirmPersonnelAction(
      context,
      title: '重置密码',
      message:
          '确认为 ${person.name} 重置密码？'
          '系统会生成新密码并只显示一次，该人员的旧密码立即失效；'
          '资料编辑不包含密码。',
      confirmLabel: '重置密码',
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final OneTimeCredential? credential = await widget.controller
          .resetPassword();
      if (!mounted) return;
      if (credential == null) return;
      await showPersonnelCredentialDialog(
        context,
        credential: credential,
        subjectLabel: person.name,
        isReset: true,
      );
      if (!mounted) return;
      setState(() => _message = '密码已重置，旧密码立即失效；新密码只显示一次。');
      await widget.onChanged();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disable(Personnel person) async {
    if (_busy) return;
    final bool confirmed = await confirmPersonnelAction(
      context,
      title: '人员离职',
      message:
          '确认将 ${person.name} 标记为已离职？'
          '离职后记录仍会保留，不会从系统中删除；该人员将无法登录。',
      confirmLabel: '标记为已离职',
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final bool ok = await widget.controller.disable();
      if (!mounted) return;
      setState(() => _message = ok ? '已标记为已离职，记录保留。' : null);
      if (ok) {
        await _affiliation?.retry();
        await widget.onChanged();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final contracts = widget.contractController;

    return PopScope<Object?>(
      // 合同草稿未提交时拦截关闭，复用人员操作统一确认处理放弃/取消。
      canPop: !_shouldGuardContracts,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        await _requestClose();
      },
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable?>[
          widget.controller,
          contracts,
        ]),
        builder: (BuildContext context, Widget? child) {
          final PersonnelDetailController controller = widget.controller;
          final Personnel? person = controller.personnel;
          final bool contractView = contracts != null && _showContracts;
          return AlertDialog(
            title: Text(
              contractView
                  ? '合同管理 · ${person?.name ?? ''}'
                  : person?.name ?? '人员资料',
              style: text.section,
            ),
            content: SizedBox(
              width: contractView ? 720 : 460,
              // 窗格根 Column 使用纵向 Expanded，必须在有限高度内承载，
              // 否则生产入口打开即产生无界高度布局错误。
              height: contractView ? 560 : null,
              child: contractView
                  ? EmployeeContractPane(
                      key: const Key('employee-contract-pane'),
                      controller: contracts,
                      employeeName: person?.name ?? '',
                      onBack: _exitContracts,
                      // 停用不可逆：确认弹窗复用人员操作的统一确认。
                      onDisableSelected: () => confirmPersonnelAction(
                        context,
                        title: '停用合同',
                        message:
                            '确认为 ${person?.name ?? '该员工'} 停用所选合同？'
                            '停用后合同立即失效且不可恢复，仅保留历史记录。',
                        confirmLabel: '停用合同',
                        danger: true,
                      ),
                      onCreated: () async {
                        await widget.onChanged();
                        _invalidateReminder();
                      },
                      onDisabled: () async {
                        await widget.onChanged();
                        _invalidateReminder();
                      },
                    )
                  : SingleChildScrollView(
                      child: _buildBody(context, controller, person),
                    ),
            ),
            actions: _buildActions(context, controller, person),
          );
        },
      ),
    );
  }

  bool get _shouldGuardContracts =>
      widget.contractController != null &&
      _showContracts &&
      widget.contractController!.hasUnsavedDraft;

  void _invalidateReminder() {
    // 建页在合同控制器之外持有提醒；这里的失效由页面回调完成。
    // onChanged 已经刷新人员列表；行级提醒由页面的提醒控制器统一失效。
    widget.onContractChanged?.call();
  }

  Widget _buildBody(
    BuildContext context,
    PersonnelDetailController controller,
    Personnel? person,
  ) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);

    if (controller.phase == AsyncPhase.loading) {
      return Row(
        children: <Widget>[
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text('正在加载人员资料', style: text.dense)),
        ],
      );
    }

    if (person == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            controller.errorMessage ?? '人员资料加载失败。',
            style: text.body.copyWith(color: colors.danger),
          ),
          const SizedBox(height: AppSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '重试',
              variant: PaperButtonVariant.secondary,
              height: 40,
              onPressed: controller.retry,
            ),
          ),
        ],
      );
    }

    final DateTime? derivedBirthday = PersonnelValidation.birthdayFromIdCard(
      person.idCard,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (person.username.isNotEmpty)
          _DetailLine(label: '登录名', value: person.username, fullText: true),
        _DetailLine(label: '姓名', value: person.name, fullText: true),
        _DetailLine(
          label: '身份证号',
          value: person.idCard.trim().isEmpty ? '未填写' : person.idCard,
          fullText: true,
        ),
        _DetailLine(
          label: '邮箱',
          value: person.email.trim().isEmpty ? '未填写' : person.email,
          fullText: true,
        ),
        _DetailLine(
          label: '生日',
          // 独立 birthday 只是后端旧字段；展示一律以合法身份证号推导为准。
          value: derivedBirthday == null
              ? '未推导'
              : AppDate.dayShort(derivedBirthday),
        ),
        _DetailLine(label: '职位', value: person.position.label),
        _DetailLine(
          label: '电话',
          value: person.phone.isEmpty ? '未填写' : person.phone,
          fullText: true,
          semanticsLabel: '电话号码 ${person.phone}',
        ),
        _DetailLine(label: 'MBTI', value: person.mbti?.label ?? '未填写'),
        _DetailLine(label: '编号', value: person.id, fullText: true),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: _labelWidth(context),
                child: Text('状态', style: text.nav),
              ),
              Expanded(child: PersonnelStatusChip(status: person.status)),
            ],
          ),
        ),
        ..._buildAffiliationSection(context),
        if (controller.failure != null) ...<Widget>[
          const SizedBox(height: AppSpace.sm),
          Text(
            controller.errorMessage ?? '操作失败。',
            style: text.dense.copyWith(color: colors.danger),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              label: '重试',
              variant: PaperButtonVariant.secondary,
              height: 40,
              onPressed: controller.retry,
            ),
          ),
        ],
        if (_message != null) ...<Widget>[
          const SizedBox(height: AppSpace.sm),
          Text(_message!, style: text.dense),
        ],
      ],
    );
  }

  List<Widget> _buildAffiliationSection(BuildContext context) {
    final affiliationController = _affiliation;
    if (affiliationController == null) return const <Widget>[];
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final PersonnelAffiliation? affiliation = affiliationController.affiliation;
    final children = <Widget>[
      const SizedBox(height: AppSpace.sm),
      const Divider(height: AppSpace.lg),
      Row(
        children: <Widget>[
          Expanded(child: Text('部门与团队归属', style: text.nav)),
          if (affiliationController.isLoading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
            ),
        ],
      ),
      const SizedBox(height: AppSpace.xs),
    ];

    if (affiliation == null && affiliationController.isLoading) {
      children.add(Text('正在加载部门与团队归属…', style: text.dense));
      return children;
    }
    if (affiliation == null) {
      children.add(
        Text(
          affiliationController.errorMessage ?? '部门与团队归属暂时不可用。',
          style: text.dense.copyWith(color: colors.danger),
        ),
      );
      final failure = affiliationController.failure;
      if (failure != null && failure.isRetryable) {
        children.add(
          Align(
            alignment: Alignment.centerLeft,
            child: PaperButton(
              key: const Key('personnel-affiliation-retry'),
              label: '重试',
              variant: PaperButtonVariant.secondary,
              height: 36,
              onPressed: affiliationController.retry,
            ),
          ),
        );
      }
      return children;
    }

    if (!affiliation.person.isEnabled) {
      children.add(Text('已离职：以下归属仅作历史展示，不具备成员或负责人资格。', style: text.dense));
    }
    if (affiliation.isEmpty) {
      children.add(
        Text(
          '该人员暂无部门或团队归属。',
          key: const Key('personnel-affiliation-empty'),
          style: text.dense.copyWith(color: colors.inkMuted),
        ),
      );
    } else {
      for (final OrgDepartment department in affiliation.departments) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const PaperIcon(
                  PaperGlyph.list,
                  size: AppIconSize.action,
                  semanticLabel: '部门',
                ),
                const SizedBox(width: AppSpace.iconText),
                Expanded(
                  child: Text(
                    '${department.name} · ${affiliation.departmentRole(department)}',
                    style: text.dense,
                  ),
                ),
                if (widget.canOpenOrganization &&
                    affiliation.canManageDepartment(department))
                  PaperButton(
                    key: Key(
                      'personnel-affiliation-department-${department.id}',
                    ),
                    label: '维护部门',
                    variant: PaperButtonVariant.secondary,
                    height: 32,
                    onPressed: _busy
                        ? null
                        : () =>
                              _requestOrganization(departmentId: department.id),
                  ),
              ],
            ),
          ),
        );
      }
      for (final OrgTeam team in affiliation.teams) {
        final department = affiliation.departmentOfTeam(team);
        children.add(
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const PaperIcon(
                  PaperGlyph.tasks,
                  size: AppIconSize.action,
                  semanticLabel: '团队',
                ),
                const SizedBox(width: AppSpace.iconText),
                Expanded(
                  child: Text(
                    '${team.name}（${department?.name ?? '部门'}）· '
                    '${affiliation.teamRole(team)}',
                    style: text.dense,
                  ),
                ),
                if (widget.canOpenOrganization &&
                    affiliation.canManageTeam(team))
                  PaperButton(
                    key: Key('personnel-affiliation-team-${team.id}'),
                    label: '维护团队',
                    variant: PaperButtonVariant.secondary,
                    height: 32,
                    onPressed: _busy
                        ? null
                        : () => _requestOrganization(teamId: team.id),
                  ),
              ],
            ),
          ),
        );
      }
    }

    final departmentSlots = affiliation.departments.where(
      (d) => d.leader?.id == affiliation.userId,
    );
    children.add(Text('负责人岗位', style: text.nav));
    if (departmentSlots.isEmpty && affiliation.teamsLed.isEmpty) {
      children.add(Text('未担任负责人', style: text.dense));
    }
    for (final department in departmentSlots) {
      children.add(Text('部门负责人：${department.name}', style: text.dense));
    }
    for (final team in affiliation.teamsLed) {
      children.add(Text('团队负责人：${team.name}', style: text.dense));
    }

    if (widget.canOpenOrganization &&
        affiliation.isEmpty &&
        affiliation.canAssignAnyDepartment) {
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: PaperButton(
            key: const Key('personnel-affiliation-assign'),
            label: '去分配部门',
            icon: PaperGlyph.plus,
            variant: PaperButtonVariant.secondary,
            height: 36,
            onPressed: _busy ? null : () => _requestOrganization(),
          ),
        ),
      );
    }
    return children;
  }

  List<Widget> _buildActions(
    BuildContext context,
    PersonnelDetailController controller,
    Personnel? person,
  ) {
    final bool mutating = controller.isMutating || _busy;
    return <Widget>[
      PaperButton(
        label: '关闭',
        variant: PaperButtonVariant.secondary,
        // 有未提交合同草稿时走统一放弃确认，不直接丢草稿。
        onPressed: () => unawaited(_requestClose()),
      ),
      // 合同入口只对管理员出现；非管理员不渲染也不发起合同请求。
      if (widget.contractController != null && person != null)
        PaperButton(
          key: const Key('personnel-detail-contracts'),
          label: _showContracts ? '返回资料' : '劳动合同',
          variant: PaperButtonVariant.secondary,
          onPressed: _showContracts ? _exitContracts : _enterContracts,
        ),
      if (person != null &&
          controller.canManageOthers &&
          !_showContracts) ...<Widget>[
        // 编辑 / 重置 / 离职都会打开后续浮层：不把等待浮层的 Future 交给按钮，
        // 否则按钮在整个浮层生命周期里停在进行中动画；防重由 _busy 与控制器负责。
        PaperButton(
          label: '编辑资料',
          icon: PaperGlyph.edit,
          variant: PaperButtonVariant.secondary,
          onPressed: mutating ? null : () => unawaited(_openEdit(person)),
        ),
        PaperButton(
          label: '重置密码',
          icon: PaperGlyph.lock,
          variant: PaperButtonVariant.secondary,
          onPressed: mutating || !controller.canResetOthersPassword
              ? null
              : () => unawaited(_resetPassword(person)),
        ),
        if (controller.canReinstate)
          PaperButton(
            label: '复职',
            onPressed: mutating ? null : () => unawaited(_reinstate(person)),
          ),
        if (controller.canDisable)
          PaperButton(
            label: '离职',
            variant: PaperButtonVariant.danger,
            onPressed: mutating ? null : () => unawaited(_disable(person)),
          ),
      ],
    ];
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    this.fullText = false,
    this.semanticsLabel,
  });

  final String label;
  final String value;
  final bool fullText;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: _labelWidth(context),
            child: Text(label, style: text.nav),
          ),
          Expanded(
            child: fullText
                ? AdminOverflowText(
                    text: value,
                    style: text.body,
                    semanticsLabel: semanticsLabel,
                  )
                : Text(value, style: text.body),
          ),
        ],
      ),
    );
  }
}
