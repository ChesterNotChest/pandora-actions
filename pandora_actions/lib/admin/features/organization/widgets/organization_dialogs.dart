import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization_controller.dart';
import '../organization_drafts.dart';
import '../organization_messages.dart';
import '../organization_models.dart';
import 'organization_common.dart';

/// 表单字段类型：单行文本或人员选择。
enum OrgFormFieldKind { text, person }

/// 表单字段声明：由页面按动作组装，对话框只负责呈现与收集。
@immutable
class OrgFormFieldSpec {
  const OrgFormFieldSpec.text({
    required this.id,
    required this.label,
    this.hint,
    this.helper,
    this.initialValue = '',
    this.requiredMessage,
  }) : kind = OrgFormFieldKind.text,
       candidates = const <OrgPerson>[];

  const OrgFormFieldSpec.person({
    required this.id,
    required this.label,
    required this.candidates,
    this.hint,
    this.helper,
    this.initialValue = '',
    this.requiredMessage,
  }) : kind = OrgFormFieldKind.person;

  final String id;
  final String label;
  final String? hint;
  final String? helper;
  final String initialValue;
  final String? requiredMessage;
  final OrgFormFieldKind kind;
  final List<OrgPerson> candidates;
}

/// 连贯的维护表单承载区（对话框）：明确目标上下文、字段校验、提交与取消。
///
/// - 目标节点与动作在标题下逐条写明，避免“当前操作及其目标”含糊；
/// - 提交失败显示明确文字；字段级错误定位到对应字段；
/// - 提交中忽略重复提交；取消不写入任何数据。
class OrganizationFormDialog extends StatefulWidget {
  const OrganizationFormDialog({
    super.key,
    required this.title,
    required this.target,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    this.noticeLines = const <String>[],
    this.danger = false,
  });

  /// 表单承载区最大宽度（布局宽度，不是视觉档位）。
  static const double maxWidth = 560;

  final String title;

  /// 当前动作及其目标（例如「为团队「A 组」任命负责人（部门：研发部）」）。
  final String target;
  final List<OrgFormFieldSpec> fields;
  final List<String> noticeLines;
  final String submitLabel;
  final bool danger;
  final Future<OrgActionResult> Function(Map<String, String> values) onSubmit;

  @override
  State<OrganizationFormDialog> createState() => _OrganizationFormDialogState();
}

class _OrganizationFormDialogState extends State<OrganizationFormDialog> {
  final Map<String, TextEditingController> _textControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _focusNodes = <String, FocusNode>{};
  final Map<String, String> _values = <String, String>{};
  final Map<String, String> _fieldErrors = <String, String>{};
  String? _message;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      _values[field.id] = field.initialValue;
      _focusNodes[field.id] = FocusNode();
      if (field.kind == OrgFormFieldKind.text) {
        _textControllers[field.id] = TextEditingController(
          text: field.initialValue,
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final errors = <String, String>{};
    for (final field in widget.fields) {
      final value = (_values[field.id] ?? '').trim();
      if (value.isEmpty && field.requiredMessage != null) {
        errors[field.id] = field.requiredMessage!;
      }
    }
    if (errors.isNotEmpty) {
      _applyErrors(errors, OrgValidationMessages.formHasErrors);
      return;
    }
    setState(() {
      _submitting = true;
      _fieldErrors.clear();
      _message = null;
    });
    final result = await widget.onSubmit(
      Map<String, String>.unmodifiable(_values),
    );
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
      return;
    }
    final failure = result.failure;
    _applyErrors(result.fieldErrors, failure?.userMessage ?? '提交失败，未产生任何变更。');
  }

  void _applyErrors(Map<String, String> errors, String message) {
    setState(() {
      _submitting = false;
      _fieldErrors
        ..clear()
        ..addAll(errors);
      _message = message;
    });
    if (errors.isNotEmpty) {
      _focusNodes[errors.keys.first]?.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Dialog(
      key: OrganizationKeys.dialog,
      backgroundColor: colors.paper,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: OrganizationFormDialog.maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _DialogHeader(
                title: widget.title,
                onClose: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: AppSpace.xs),
              OrganizationNoticeBlock(
                lines: <String>[widget.target, ...widget.noticeLines],
                icon: widget.danger ? PaperGlyph.warning : PaperGlyph.info,
                tone: widget.danger
                    ? OrganizationNoticeTone.warning
                    : OrganizationNoticeTone.info,
                semanticLabel: '当前操作及其目标',
              ),
              const SizedBox(height: AppSpace.md),
              for (final field in widget.fields) ...[
                _buildField(field, colors, text),
                const SizedBox(height: AppSpace.sm),
              ],
              if (_message != null) ...[
                OrganizationNoticeBlock(
                  key: OrganizationKeys.dialogError,
                  lines: <String>[_message!],
                  icon: PaperGlyph.warning,
                  tone: OrganizationNoticeTone.danger,
                  semanticLabel: '提交失败',
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PaperButton(
                    key: OrganizationKeys.dialogCancel,
                    label: '取消',
                    variant: PaperButtonVariant.secondary,
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  PaperButton(
                    key: OrganizationKeys.dialogSubmit,
                    label: widget.submitLabel,
                    variant: widget.danger
                        ? PaperButtonVariant.danger
                        : PaperButtonVariant.primary,
                    onPressed: _submitting ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    OrgFormFieldSpec field,
    AppColors colors,
    AppTextStyles text,
  ) {
    final error = _fieldErrors[field.id];
    switch (field.kind) {
      case OrgFormFieldKind.text:
        return PaperTextField(
          key: OrganizationKeys.formField(field.id),
          label: field.label,
          hintText: field.hint,
          helperText: field.helper,
          controller: _textControllers[field.id],
          focusNode: _focusNodes[field.id],
          errorText: error,
          textInputAction: TextInputAction.next,
          onChanged: (value) => _values[field.id] = value,
        );
      case OrgFormFieldKind.person:
        if (field.candidates.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                field.label,
                style: text.dense.copyWith(color: colors.inkMuted),
              ),
              const SizedBox(height: AppSpace.xxs),
              OrganizationNoticeBlock(
                lines: const <String>[OrgValidationMessages.noCandidateUsers],
                icon: PaperGlyph.warning,
                tone: OrganizationNoticeTone.warning,
                semanticLabel: '${field.label}没有可选人员',
              ),
            ],
          );
        }
        final value = _values[field.id];
        return PaperDropdownField<String>(
          key: OrganizationKeys.formField(field.id),
          label: field.label,
          hintText: field.hint ?? '从用户目录中选择（按姓名排序）',
          value: (value == null || value.isEmpty) ? null : value,
          errorText: error,
          items: <PaperDropdownItem<String>>[
            for (final person in field.candidates)
              PaperDropdownItem<String>(
                value: person.id,
                label: person.displayLabel,
              ),
          ],
          onChanged: (String? selected) =>
              setState(() => _values[field.id] = selected ?? ''),
        );
    }
  }
}

/// 明确的确认流程：目标、影响与规则逐条显示，确认前不写入任何数据。
class OrganizationConfirmDialog extends StatefulWidget {
  const OrganizationConfirmDialog({
    super.key,
    required this.title,
    required this.target,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    this.rules = const <String>[],
    this.danger = true,
  });

  static const double maxWidth = OrganizationFormDialog.maxWidth;

  final String title;
  final String target;
  final String message;
  final List<String> rules;
  final String confirmLabel;
  final bool danger;
  final Future<OrgActionResult> Function() onConfirm;

  @override
  State<OrganizationConfirmDialog> createState() =>
      _OrganizationConfirmDialogState();
}

class _OrganizationConfirmDialogState extends State<OrganizationConfirmDialog> {
  bool _submitting = false;
  String? _message;

  Future<void> _confirm() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _message = null;
    });
    final result = await widget.onConfirm();
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _message = result.failure?.userMessage ?? '操作失败，未产生任何变更。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Dialog(
      key: OrganizationKeys.dialog,
      backgroundColor: colors.paper,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: OrganizationConfirmDialog.maxWidth,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _DialogHeader(
                title: widget.title,
                onClose: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: AppSpace.xs),
              OrganizationNoticeBlock(
                lines: <String>[widget.target, widget.message],
                icon: widget.danger ? PaperGlyph.warning : PaperGlyph.info,
                tone: widget.danger
                    ? OrganizationNoticeTone.warning
                    : OrganizationNoticeTone.info,
                semanticLabel: '确认操作及其目标',
              ),
              if (widget.rules.isNotEmpty) ...[
                const SizedBox(height: AppSpace.sm),
                Text('规则与影响', style: text.nav),
                const SizedBox(height: AppSpace.xs),
                OrganizationNoticeBlock(
                  lines: widget.rules,
                  icon: PaperGlyph.info,
                  tone: OrganizationNoticeTone.info,
                  semanticLabel: '规则与影响',
                ),
              ],
              if (_message != null) ...[
                const SizedBox(height: AppSpace.sm),
                OrganizationNoticeBlock(
                  key: OrganizationKeys.dialogError,
                  lines: <String>[_message!],
                  icon: PaperGlyph.warning,
                  tone: OrganizationNoticeTone.danger,
                  semanticLabel: '操作失败',
                ),
              ],
              const SizedBox(height: AppSpace.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  PaperButton(
                    key: OrganizationKeys.dialogCancel,
                    label: '取消',
                    variant: PaperButtonVariant.secondary,
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  PaperButton(
                    key: OrganizationKeys.dialogSubmit,
                    label: widget.confirmLabel,
                    variant: widget.danger
                        ? PaperButtonVariant.danger
                        : PaperButtonVariant.primary,
                    onPressed: _submitting ? null : _confirm,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({required this.title, this.onClose});

  final String title;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final text = AppTheme.text(context);
    return Row(
      children: [
        Expanded(
          // 对话框标题按内容换行完整呈现，不截断。
          child: Text(title, style: text.section),
        ),
        PaperIconButton(
          glyph: PaperGlyph.close,
          semanticLabel: '关闭对话框（不提交）',
          tooltip: '关闭（不提交）',
          enabled: onClose != null,
          onPressed: onClose,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 各维护动作的入口：明确的表单/确认流程，目标节点与动作在标题下写清。
// 校验失败与后端拒绝一律留在对话框内显示，绝不转写为成功。
// ---------------------------------------------------------------------------

/// 新建部门并任命部门负责人（管理员/创始人）。
Future<void> showCreateDepartmentDialog(
  BuildContext context,
  AdminOrganizationController controller,
) async {
  final candidates = controller.leaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: '新建部门',
      target: '在公司组织下新建一个部门，并任命该部门的负责人。',
      noticeLines: <String>[
        '部门创建仅限管理员或创始人；部门名称与部门负责人必填。',
        '指定的部门负责人必须是一名已存在的用户。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        const OrgFormFieldSpec.text(
          id: OrgFieldIds.name,
          label: '部门名称',
          // 提示给示例、错误给动作要求：两者措辞不同，界面与断言都能区分“还没填”和“填错了”。
          hint: '例如：研发部',
          requiredMessage: OrgValidationMessages.departmentNameRequired,
        ),
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '部门负责人',
          candidates: candidates,
          hint: '从用户目录中选择',
          requiredMessage: OrgValidationMessages.departmentLeaderRequired,
        ),
      ],
      submitLabel: '创建部门',
      onSubmit: (values) => controller.createDepartment(
        NewDepartmentDraft(
          name: values[OrgFieldIds.name] ?? '',
          leaderUserId: values[OrgFieldIds.leader] ?? '',
        ),
      ),
    ),
  );
}

/// 修改部门名称与部门负责人。
Future<void> showUpdateDepartmentDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
) async {
  final candidates = controller.leaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: '修改部门',
      target: '修改部门「${department.name}」的名称与负责人。',
      noticeLines: <String>[
        '修改只影响部门记录本身，不改变其下团队与成员关系。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.text(
          id: OrgFieldIds.name,
          label: '部门名称',
          hint: '例如：市场部',
          initialValue: department.name,
          requiredMessage: OrgValidationMessages.departmentNameRequired,
        ),
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '部门负责人',
          candidates: candidates,
          hint: '从用户目录中选择',
          initialValue: department.leader?.id ?? '',
          requiredMessage: OrgValidationMessages.departmentLeaderRequired,
        ),
      ],
      submitLabel: '保存修改',
      onSubmit: (values) => controller.updateDepartment(
        DepartmentUpdateDraft(
          departmentId: department.id,
          name: values[OrgFieldIds.name] ?? '',
          leaderUserId: values[OrgFieldIds.leader] ?? '',
        ),
      ),
    ),
  );
}

/// 逻辑删除部门：规则与影响逐条显示后确认。
Future<void> showDeleteDepartmentDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
) async {
  final rule = DepartmentDeletionRule(
    departmentName: department.name,
    teamCount: department.teamCount,
    teamNames: department.teams
        .map((team) => team.name)
        .toList(growable: false),
  );
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationConfirmDialog(
      title: '删除部门',
      target: '部门「${department.name}」（负责人：${leaderLabel(department.leader)}）',
      message: '确认删除该部门？删除后该部门与其下团队都不再作为有效组织节点展示。',
      rules: rule.lines,
      confirmLabel: '确认删除',
      danger: true,
      onConfirm: () => controller.deleteDepartment(
        DepartmentDeletion(departmentId: department.id),
      ),
    ),
  );
}

/// 在部门下新建团队并任命负责人。
Future<void> showCreateTeamDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
) async {
  final candidates = controller.leaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: '新建团队',
      target: '在部门「${department.name}」下新建团队，并任命团队负责人。',
      noticeLines: <String>[
        '新团队归属该部门，创建后不可改属其他部门。',
        '团队负责人的用户—部门关系必须包含「${department.name}」；不满足时会被拒绝，'
            '本页不自动补建部门关系。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        const OrgFormFieldSpec.text(
          id: OrgFieldIds.name,
          label: '团队名称',
          hint: '例如：后端组',
          requiredMessage: OrgValidationMessages.teamNameRequired,
        ),
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '团队负责人',
          candidates: candidates,
          hint: '从用户目录中选择',
          requiredMessage: OrgValidationMessages.teamLeaderRequired,
        ),
      ],
      submitLabel: '创建团队',
      onSubmit: (values) => controller.createTeam(
        NewTeamDraft(
          departmentId: department.id,
          name: values[OrgFieldIds.name] ?? '',
          leaderUserId: values[OrgFieldIds.leader] ?? '',
        ),
      ),
    ),
  );
}

/// 修改团队名称与负责人（可清空负责人；所属部门不可变更）。
Future<void> showUpdateTeamDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
  OrgTeam team,
) async {
  final candidates = controller.leaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: '修改团队',
      target: '团队「${team.name}」（归属部门：${department.name}）',
      noticeLines: <String>[
        '团队所属部门不可变更；如需换部门，应新建团队并由服务端旧关系保留。',
        '负责人可留空表示暂不任命；非空时其用户—部门关系必须包含「${department.name}」。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.text(
          id: OrgFieldIds.name,
          label: '团队名称',
          hint: '例如：后端组',
          initialValue: team.name,
          requiredMessage: OrgValidationMessages.teamNameRequired,
        ),
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '团队负责人（可留空）',
          candidates: candidates,
          hint: '从用户目录中选择；留空表示暂不任命',
          initialValue: team.leader?.id ?? '',
        ),
      ],
      submitLabel: '保存团队',
      onSubmit: (values) => controller.updateTeam(
        TeamUpdateDraft(
          teamId: team.id,
          name: values[OrgFieldIds.name] ?? '',
          leaderUserId: values[OrgFieldIds.leader] ?? '',
        ),
      ),
    ),
  );
}

/// 逻辑删除团队：不删除用户、成员关系或任务记录。
Future<void> showDeleteTeamDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
  OrgTeam team,
) async {
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationConfirmDialog(
      title: '删除团队',
      target: '团队「${team.name}」（部门：${department.name}）',
      message: '确认逻辑删除该团队？团队不再作为有效组织节点展示。',
      rules: <String>[
        '团队成员关系记录保留，不删除用户。',
        '任务与日志记录保持保留，不受团队删除影响。',
        '团队不会被改属其他部门，也不能从本页恢复。',
      ],
      confirmLabel: '删除团队',
      onConfirm: () => controller.deleteTeam(TeamDeletion(teamId: team.id)),
    ),
  );
}

/// 任命/更换团队负责人。
Future<void> showAssignLeaderDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
  OrgTeam team,
) async {
  final candidates = controller.leaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: team.leader == null ? '任命团队负责人' : '更换团队负责人',
      target: '团队「${team.name}」（部门：${department.name}）',
      noticeLines: <String>[
        '当前负责人：${leaderLabel(team.leader)}。',
        '负责人必须已具有「${department.name}」的用户—部门关系；不满足时会被拒绝，'
            '本页不自动补建部门关系。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '团队负责人',
          candidates: candidates,
          hint: '从用户目录中选择',
          initialValue: team.leader?.id ?? '',
          requiredMessage: OrgValidationMessages.teamLeaderRequired,
        ),
      ],
      submitLabel: team.leader == null ? '任命负责人' : '保存负责人',
      onSubmit: (values) => controller.assignTeamLeader(
        LeaderAssignment(
          teamId: team.id,
          leaderUserId: values[OrgFieldIds.leader] ?? '',
        ),
      ),
    ),
  );
}

/// 为团队新增成员关系。
Future<void> showAddMemberDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgTeam team,
) async {
  final candidates = controller.memberCandidatesFor(team);
  final departmentName =
      controller.snapshot?.departmentOfTeam(team.id)?.name ?? team.departmentId;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      title: '添加团队成员',
      target: '团队「${team.name}」（部门：$departmentName）',
      noticeLines: <String>[
        '当前成员 ${team.memberCount} 名；候选列表已排除现有成员。',
        '成员的用户—部门关系必须包含「$departmentName」；不满足时会被拒绝，'
            '本页不自动补建部门关系。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.person(
          id: OrgFieldIds.member,
          label: '团队成员',
          candidates: candidates,
          hint: '从用户目录中选择（已排除现有成员）',
          requiredMessage: OrgValidationMessages.memberRequired,
        ),
      ],
      submitLabel: '添加成员',
      onSubmit: (values) => controller.addTeamMember(
        MemberAddition(
          teamId: team.id,
          userId: values[OrgFieldIds.member] ?? '',
        ),
      ),
    ),
  );
}

/// 移除团队成员关系（不删除用户或团队记录）。
Future<void> showRemoveMemberDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgTeam team,
  OrgPerson member,
) async {
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationConfirmDialog(
      title: '移除团队成员',
      target: '用户「${member.displayLabel}」／团队「${team.name}」',
      message: '确认移除该用户与团队的成员关系？',
      rules: const <String>[
        '只移除这一条用户—团队关系，其它团队归属不受影响。',
        '不删除用户或团队记录，也不改变用户—部门关系。',
        '移除后该用户不再出现在本团队成员列表中。',
      ],
      confirmLabel: '确认移除',
      danger: true,
      onConfirm: () => controller.removeTeamMember(
        MemberRemoval(teamId: team.id, userId: member.id),
      ),
    ),
  );
}
