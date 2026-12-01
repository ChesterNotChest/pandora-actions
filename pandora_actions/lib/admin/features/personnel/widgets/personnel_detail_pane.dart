import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_admission.dart';
import '../personnel_affiliation_controller.dart';
import '../personnel_detail_controller.dart';
import '../personnel_form_controller.dart';
import '../personnel_models.dart';
import '../personnel_repository.dart';
import '../personnel_validation.dart';
import '../../organization/organization_models.dart';
import '../../organization/organization_repository.dart';
import 'personnel_confirm_dialog.dart';
import 'personnel_credential_dialog.dart';
import 'personnel_status_chip.dart';

/// 详情标签列宽度：随系统字号放宽。
///
/// 「身份证号」是四个中文字，比「登录名」宽，因此按 72 起算：既避免 1.3 字号下
/// 标签与值贴在一起，也不让四字标签折行。
double _labelWidth(BuildContext context) =>
    72 * MediaQuery.textScalerOf(context).scale(1);

class PersonnelDetailPane extends StatefulWidget {
  const PersonnelDetailPane({
    super.key,
    required this.userId,
    required this.repository,
    required this.access,
    required this.onChanged,
    this.organizationRepository,
    this.onOpenOrganization,
    this.onOpenContracts,
  });

  final String userId;
  final AdminPersonnelRepository repository;
  final PersonnelAccess access;
  final Future<void> Function() onChanged;
  final OrganizationRepository? organizationRepository;
  final OpenOrganizationForPersonnel? onOpenOrganization;
  final VoidCallback? onOpenContracts;

  @override
  State<PersonnelDetailPane> createState() => PersonnelDetailPaneState();
}

class PersonnelDetailPaneState extends State<PersonnelDetailPane> {
  late final PersonnelDetailController _controller = PersonnelDetailController(
    repository: widget.repository,
    access: widget.access,
  );
  PersonnelFormController? _form;
  TextEditingController? _name, _idCard, _email, _phone;
  String? _message;
  bool _busy = false;
  bool _confirmingLeave = false;
  bool _reportedAdmissionDenied = false;
  PersonnelAffiliationController? _affiliation;
  bool _refreshOnOrganizationReturn = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleControllerChanged);
    _controller.load(widget.userId);
    final organization = widget.organizationRepository;
    if (organization != null) {
      _affiliation = PersonnelAffiliationController(repository: organization);
      _affiliation!.addListener(_handleAffiliationChanged);
      unawaited(_affiliation!.load(widget.userId));
    }
  }

  Future<void> onRouteReturned() async {
    // The create-and-assign flow can also cover the personnel route.
    _refreshOnOrganizationReturn = false;
    await _refreshAfterOrganization();
  }

  Future<void> _refreshAfterOrganization() async {
    await _controller.retry();
    if (!mounted) return;
    await _affiliation?.retry();
    if (mounted) await widget.onChanged();
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    _affiliation?.removeListener(_handleAffiliationChanged);
    _affiliation?.dispose();
    _disposeForm();
    _controller.dispose();
    super.dispose();
  }

  void _handleAffiliationChanged() {
    if (mounted) setState(() {});
  }

  Future<bool> mayLeave() async {
    if (_busy || _controller.isMutating || _confirmingLeave) return false;
    final form = _form;
    if (form == null) return true;
    if (form.isSubmitting) return false;
    final original = form.editing!;
    final v = form.values;
    final dirty =
        v.name != original.name ||
        v.idCard != original.idCard ||
        v.email != original.email ||
        v.phone != original.phone ||
        v.mbti != original.mbti;
    if (!dirty) {
      setState(_disposeForm);
      return true;
    }
    _confirmingLeave = true;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('尚有未保存的资料'),
        content: const Text('请选择保存、放弃修改，或继续编辑。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: const Text('继续编辑'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: const Text('放弃修改'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    _confirmingLeave = false;
    if (choice == 'discard') {
      if (!mounted) return false;
      setState(_disposeForm);
      return true;
    }
    if (choice == 'save') return _saveEdit();
    return false;
  }

  Future<void> _requestOrganization({
    String? departmentId,
    String? teamId,
  }) async {
    final handler = widget.onOpenOrganization;
    if (handler == null || _busy || !await mayLeave() || !mounted) return;
    _refreshOnOrganizationReturn = true;
    await handler(
      userId: widget.userId,
      departmentId: departmentId,
      teamId: teamId,
    );
    // GoRouter applies a push asynchronously; inspect visibility after that frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    // Test/embedded callbacks may complete without covering this route.
    // Production navigation completes immediately; refresh when it is current again.
    if (_refreshOnOrganizationReturn &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      _refreshOnOrganizationReturn = false;
      await _refreshAfterOrganization();
    }
  }

  void _disposeForm() {
    _form?.dispose();
    _form = null;
    _name?.dispose();
    _idCard?.dispose();
    _email?.dispose();
    _phone?.dispose();
    _name = _idCard = _email = _phone = null;
  }

  void _openEdit(Personnel person) {
    if (_busy || _form != null) return;
    setState(() {
      _form = PersonnelFormController(
        repository: widget.repository,
        access: widget.access,
        editing: person,
      );
      _name = TextEditingController(text: person.name);
      _idCard = TextEditingController(text: person.idCard);
      _email = TextEditingController(text: person.email);
      _phone = TextEditingController(text: person.phone);
      _message = null;
    });
  }

  Future<bool> _saveEdit() async {
    final form = _form;
    if (form == null) return true;
    final result = await form.submit();
    if (!mounted || result == null) return false;
    _controller.replace(result.personnel);
    setState(() {
      _disposeForm();
      _message = '资料已保存。';
    });
    await widget.onChanged();
    return true;
  }

  /// 详情/写动作收到管理端准入拒绝时同样上报外壳（普通 FORBIDDEN 不上报）。
  void _handleControllerChanged() {
    if (!mounted || _reportedAdmissionDenied) return;
    final bool reported = reportPersonnelAdmissionDenied(
      context,
      _controller.failure,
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
      final ok = await _controller.reinstate();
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
      final OneTimeCredential? credential = await _controller.resetPassword();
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
      final bool ok = await _controller.disable();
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

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final PersonnelDetailController controller = _controller;
        final Personnel? person = controller.personnel;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(person?.name ?? '人员资料', style: text.section),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final action in _buildActions(
                    context,
                    controller,
                    person,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: action,
                    ),
                ],
              ),
            ),
            const Divider(height: 24),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: _form == null
                    ? _buildBody(context, controller, person)
                    : AnimatedBuilder(
                        animation: _form!,
                        builder: (context, _) =>
                            _buildBody(context, controller, person),
                      ),
              ),
            ),
          ],
        );
      },
    );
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
      _form?.values.idCard ?? person.idCard,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (person.username.isNotEmpty)
          _DetailLine(label: '登录名', value: person.username, fullText: true),
        _editableLine(
          '姓名',
          person.name,
          _name,
          PersonnelField.name,
          _form?.updateName,
        ),
        _editableLine(
          '身份证号',
          person.idCard,
          _idCard,
          PersonnelField.idCard,
          _form?.updateIdCard,
        ),
        _editableLine(
          '邮箱',
          person.email,
          _email,
          PersonnelField.email,
          _form?.updateEmail,
        ),
        _DetailLine(
          label: '生日',
          // 独立 birthday 只是后端旧字段；展示一律以合法身份证号推导为准。
          value: derivedBirthday == null
              ? '未推导'
              : AppDate.dayShort(derivedBirthday),
        ),
        _DetailLine(label: '职位', value: person.position.label),
        if (_form != null) ...[
          Text('角色由组织任命决定', style: text.dense),
          if (widget.onOpenOrganization != null && !person.isRoot)
            TextButton(
              onPressed: () => unawaited(_requestOrganization()),
              child: const Text('前往组织页任命'),
            ),
          const SizedBox(height: AppSpace.sm),
        ],
        _editableLine(
          '电话',
          person.phone,
          _phone,
          PersonnelField.phone,
          _form?.updatePhone,
        ),
        if (_form == null)
          _DetailLine(label: 'MBTI', value: person.mbti?.label ?? '未填写')
        else
          PaperDropdownField<String>(
            key: const Key('personnel-inline-mbti'),
            label: 'MBTI',
            value: _form!.values.mbti?.label ?? '',
            items: [
              const PaperDropdownItem(value: '', label: '未填写'),
              for (final type in MbtiType.values)
                PaperDropdownItem(value: type.label, label: type.label),
            ],
            onChanged: (value) => _form!.updateMbti(
              value == null || value.isEmpty ? null : MbtiType.tryParse(value),
            ),
          ),
        if (_form?.submitError != null)
          Text(
            _form!.submitError!,
            style: text.dense.copyWith(color: colors.danger),
          ),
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

  Widget _editableLine(
    String label,
    String value,
    TextEditingController? input,
    PersonnelField field,
    ValueChanged<String>? onChanged,
  ) {
    if (input == null) {
      return _DetailLine(
        label: label,
        value: value.isEmpty ? '未填写' : value,
        fullText: true,
        semanticsLabel: label == '电话' ? '电话号码 $value' : null,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: PaperTextField(
        key: Key('personnel-inline-${field.name}'),
        label: label,
        controller: input,
        errorText: _form?.fieldError(field),
        onChanged: onChanged,
      ),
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
                if (widget.onOpenOrganization != null &&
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
                        : () => unawaited(
                            _requestOrganization(departmentId: department.id),
                          ),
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
                if (widget.onOpenOrganization != null &&
                    affiliation.canManageTeam(team))
                  PaperButton(
                    key: Key('personnel-affiliation-team-${team.id}'),
                    label: '维护团队',
                    variant: PaperButtonVariant.secondary,
                    height: 32,
                    onPressed: _busy
                        ? null
                        : () =>
                              unawaited(_requestOrganization(teamId: team.id)),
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

    if (widget.onOpenOrganization != null &&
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
            onPressed: _busy ? null : () => unawaited(_requestOrganization()),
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
      if (_form != null) ...[
        PaperButton(
          label: '保存',
          onPressed: _form!.isSubmitting
              ? null
              : () async {
                  await _saveEdit();
                },
        ),
        PaperButton(
          label: '取消',
          variant: PaperButtonVariant.secondary,
          onPressed: _form!.isSubmitting
              ? null
              : () {
                  setState(_disposeForm);
                },
        ),
      ],
      if (_form == null &&
          person != null &&
          controller.canManageOthers) ...<Widget>[
        // 编辑 / 重置 / 离职都会打开后续浮层：不把等待浮层的 Future 交给按钮，
        // 否则按钮在整个浮层生命周期里停在进行中动画；防重由 _busy 与控制器负责。
        PaperButton(
          label: '编辑资料',
          icon: PaperGlyph.edit,
          variant: PaperButtonVariant.secondary,
          onPressed: mutating ? null : () => _openEdit(person),
        ),
        if (widget.onOpenContracts != null)
          PaperButton(
            label: '管理合同',
            variant: PaperButtonVariant.secondary,
            onPressed: mutating ? null : widget.onOpenContracts,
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
