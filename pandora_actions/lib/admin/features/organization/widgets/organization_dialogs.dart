import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../organization_controller.dart';
import '../organization_drafts.dart';
import '../organization_failure.dart';
import '../organization_messages.dart';
import '../organization_models.dart';
import '../organization_people_lookup_repository.dart';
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
       candidates = const <OrgPerson>[],
       emptyMessage = null,
       showIdentityFilter = false;

  const OrgFormFieldSpec.person({
    required this.id,
    required this.label,
    required this.candidates,
    this.hint,
    this.helper,
    this.initialValue = '',
    this.requiredMessage,
    this.emptyMessage,
    this.showIdentityFilter = false,
  }) : kind = OrgFormFieldKind.person;

  final String id;
  final String label;
  final String? hint;
  final String? helper;
  final String initialValue;
  final String? requiredMessage;
  final OrgFormFieldKind kind;
  final List<OrgPerson> candidates;

  /// 人员候选为空时的可操作说明；未提供时使用通用的「没有可选用户」文案。
  final String? emptyMessage;

  /// 候选包含多种身份时，是否提供按身份筛选；筛选只影响呈现，不改变权限。
  final bool showIdentityFilter;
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
    this.onJoinDepartment,
    this.peopleRepository = const UnavailablePeopleLookupRepository(),
  });

  /// 表单承载区最大宽度（布局宽度，不是视觉档位）。
  static const double maxWidth = 560;

  final String title;
  final PeopleLookupRepository peopleRepository;

  /// 当前动作及其目标（例如「为团队「A 组」任命负责人（部门：研发部）」）。
  final String target;
  final List<OrgFormFieldSpec> fields;
  final List<String> noticeLines;
  final String submitLabel;
  final bool danger;
  final Future<OrgActionResult> Function(Map<String, String> values) onSubmit;

  /// 显式确认后为目标人员加入目标部门；成功只刷新事实，不自动重试原动作。
  final Future<OrgActionResult> Function(OrgDepartmentJoinProposal proposal)?
  onJoinDepartment;

  @override
  State<OrganizationFormDialog> createState() => _OrganizationFormDialogState();
}

class _OrganizationFormDialogState extends State<OrganizationFormDialog> {
  final Map<String, TextEditingController> _textControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _focusNodes = <String, FocusNode>{};
  final Map<String, String> _values = <String, String>{};
  final Map<String, String> _fieldErrors = <String, String>{};
  final Map<String, String> _identityFilters = <String, String>{};
  String? _message;
  String? _recoveryMessage;
  OrgDepartmentJoinProposal? _joinProposal;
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
      _recoveryMessage = null;
      _joinProposal = null;
    });
    OrgActionResult result;
    try {
      result = await widget.onSubmit(Map<String, String>.unmodifiable(_values));
    } on AppFailure catch (failure) {
      result = OrgActionResult.failed(
        failure,
        fieldErrors: OrganizationFailures.fieldErrorsOf(failure),
      );
    } on Object catch (error) {
      // 接住表单异步异常：不猜测错误文本，只显示统一失败，保留字段与可重试动作。
      result = OrgActionResult.failed(AppFailure.unknown(cause: error));
    }
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
      return;
    }
    final failure = result.failure;
    _applyErrors(
      result.fieldErrors,
      failure?.userMessage ?? '提交失败，请重试或刷新后确认最新状态。',
      joinProposal: result.departmentJoins.firstOrNull,
    );
  }

  void _applyErrors(
    Map<String, String> errors,
    String message, {
    OrgDepartmentJoinProposal? joinProposal,
  }) {
    setState(() {
      _submitting = false;
      _fieldErrors
        ..clear()
        ..addAll(errors);
      _message = message;
      _joinProposal = joinProposal;
    });
    if (errors.isNotEmpty) {
      _focusNodes[errors.keys.first]?.requestFocus();
    }
  }

  /// 字段被编辑后，旧的恢复目标不再保证与当前草稿一致，收起恢复入口。
  void _markEdited() {
    if (_joinProposal == null && _recoveryMessage == null) return;
    setState(() {
      _joinProposal = null;
      _recoveryMessage = null;
    });
  }

  Future<void> _joinTargetDepartment(OrgDepartmentJoinProposal proposal) async {
    final join = widget.onJoinDepartment;
    if (join == null) return;
    final joined = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _DepartmentJoinConfirmDialog(
        proposal: proposal,
        onConfirm: () => join(proposal),
      ),
    );
    if (!mounted || joined != true) return;
    setState(() {
      _joinProposal = null;
      _recoveryMessage =
          '已为「${proposal.personName}」加入部门「${proposal.departmentName}」。'
          '请再次提交原操作。';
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
              if (_recoveryMessage != null) ...[
                OrganizationNoticeBlock(
                  key: OrganizationKeys.dialogRecovery,
                  lines: <String>[_recoveryMessage!],
                  icon: PaperGlyph.check,
                  tone: OrganizationNoticeTone.success,
                  semanticLabel: '部门已添加，可再次提交',
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              if (_joinProposal != null && widget.onJoinDepartment != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '将「${_joinProposal!.personName}」加入所属部门'
                        '「${_joinProposal!.departmentName}」后，请再次提交原操作。',
                        style: text.dense.copyWith(color: colors.inkMuted),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    PaperButton(
                      key: OrganizationKeys.joinDepartment,
                      label: '加入所属部门',
                      icon: PaperGlyph.plus,
                      variant: PaperButtonVariant.secondary,
                      height: 36,
                      onPressed: _submitting
                          ? null
                          : () {
                              // 打开确认窗口的动作不返回 Future，避免按钮在窗口
                              // 整个生命周期里停留在提交中。
                              unawaited(_joinTargetDepartment(_joinProposal!));
                            },
                    ),
                  ],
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
          onChanged: (value) {
            _values[field.id] = value;
            _markEdited();
          },
        );
      case OrgFormFieldKind.person:
        final identityFilter = _identityFilters[field.id] ?? '';
        final positions = <OrgPosition>{
          for (final person in field.candidates)
            if (person.position != OrgPosition.unknown) person.position,
        }.toList()..sort((a, b) => a.index.compareTo(b.index));
        final visibleCandidates = identityFilter.isEmpty
            ? field.candidates
            : field.candidates
                  .where((person) => person.position.name == identityFilter)
                  .toList(growable: false);
        final value = _values[field.id] ?? '';
        final valueInCandidates = field.candidates.any(
          (person) => person.id == value,
        );
        final selectedPerson = field.candidates.firstWhereOrNull(
          (person) => person.id == value,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (field.showIdentityFilter && positions.length > 1) ...[
              PaperDropdownField<String>(
                key: OrganizationKeys.identityFilter(field.id),
                label: '按身份筛选',
                hintText: '全部身份',
                value: identityFilter.isEmpty ? null : identityFilter,
                items: <PaperDropdownItem<String>>[
                  const PaperDropdownItem<String>(value: '', label: '全部身份'),
                  for (final position in positions)
                    PaperDropdownItem<String>(
                      value: position.name,
                      label: position.label,
                    ),
                ],
                onChanged: (String? selected) {
                  final next = selected ?? '';
                  setState(() {
                    _identityFilters[field.id] = next;
                    final selectedPerson = field.candidates.firstWhereOrNull(
                      (person) => person.id == _values[field.id],
                    );
                    if (next.isNotEmpty &&
                        selectedPerson?.position.name != next) {
                      _values[field.id] = '';
                    }
                    _joinProposal = null;
                    _recoveryMessage = null;
                  });
                },
              ),
              const SizedBox(height: AppSpace.xs),
            ],
            if (visibleCandidates.isEmpty)
              OrganizationNoticeBlock(
                lines: <String>[
                  field.candidates.isEmpty
                      ? field.emptyMessage ?? '没有可选用户。'
                      : OrgValidationMessages.noIdentityCandidates,
                ],
                icon: PaperGlyph.info,
                tone: OrganizationNoticeTone.info,
                semanticLabel: '${field.label}没有可选人员',
              ),
            Column(
              key: OrganizationKeys.formField(field.id),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(field.label, style: text.dense),
                if (value.isNotEmpty)
                  InputChip(
                    label: Text(
                      valueInCandidates
                          ? selectedPerson!.displayLabel
                          : '当前人员信息不完整',
                    ),
                    deleteButtonTooltipMessage: '移除已选人员',
                    onDeleted: _submitting
                        ? null
                        : () => setState(() {
                            _values[field.id] = '';
                            _markEdited();
                          }),
                  ),
                PaperButton(
                  label: '选择职工',
                  variant: PaperButtonVariant.secondary,
                  onPressed: _submitting || visibleCandidates.isEmpty
                      ? null
                      : () async {
                          final result = await showPeoplePicker(
                            context,
                            repository: widget.peopleRepository,
                            title: field.label,
                            multiple: false,
                            scope: PeopleLookupScope(
                              key: 'organization-${field.id}',
                              allowedPersonIds: visibleCandidates
                                  .map((person) => person.id)
                                  .toSet(),
                              requireBusinessAccess: false,
                            ),
                            selected: [
                              if (value.isNotEmpty)
                                LookupPerson(
                                  id: value,
                                  name: selectedPerson?.name ?? '当前人员信息不完整',
                                  username: selectedPerson?.username ?? '',
                                  position:
                                      selectedPerson?.position.label ?? '',
                                ),
                            ],
                          );
                          if (!mounted || result == null) return;
                          if (result.any(
                            (person) => !visibleCandidates.any(
                              (candidate) => candidate.id == person.id,
                            ),
                          )) {
                            return;
                          }
                          setState(() {
                            _values[field.id] = result.isEmpty
                                ? ''
                                : result.single.id;
                            _markEdited();
                          });
                        },
                ),
                if (error != null)
                  Text(error, style: text.dense.copyWith(color: colors.danger)),
              ],
            ),
          ],
        );
    }
  }
}

/// 显式确认：为目标人员加入其所属部门。成功后只刷新事实并返回原表单，
/// 不自动重试原团队动作。
class _DepartmentJoinConfirmDialog extends StatefulWidget {
  const _DepartmentJoinConfirmDialog({
    required this.proposal,
    required this.onConfirm,
  });

  final OrgDepartmentJoinProposal proposal;
  final Future<OrgActionResult> Function() onConfirm;

  @override
  State<_DepartmentJoinConfirmDialog> createState() =>
      _DepartmentJoinConfirmDialogState();
}

class _DepartmentJoinConfirmDialogState
    extends State<_DepartmentJoinConfirmDialog> {
  bool _submitting = false;
  String? _message;

  Future<void> _confirm() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _message = null;
    });
    OrgActionResult result;
    try {
      result = await widget.onConfirm();
    } on AppFailure catch (failure) {
      result = OrgActionResult.failed(failure);
    } on Object catch (error) {
      result = OrgActionResult.failed(AppFailure.unknown(cause: error));
    }
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _message = result.failure?.userMessage ?? '加入部门失败，请重试或刷新后确认最新状态。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Dialog(
      key: OrganizationKeys.joinDepartmentDialog,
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
            children: <Widget>[
              _DialogHeader(
                title: '加入所属部门',
                onClose: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: AppSpace.xs),
              OrganizationNoticeBlock(
                lines: <String>[
                  '人员「${widget.proposal.personName}」',
                  '部门「${widget.proposal.departmentName}」',
                  '加入后请回到原表单再次提交。',
                ],
                icon: PaperGlyph.warning,
                tone: OrganizationNoticeTone.warning,
                semanticLabel: '确认加入的部门与人员',
              ),
              if (_message != null) ...[
                const SizedBox(height: AppSpace.sm),
                OrganizationNoticeBlock(
                  key: OrganizationKeys.joinDepartmentError,
                  lines: <String>[_message!],
                  icon: PaperGlyph.warning,
                  tone: OrganizationNoticeTone.danger,
                  semanticLabel: '加入部门失败',
                ),
              ],
              const SizedBox(height: AppSpace.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  PaperButton(
                    key: OrganizationKeys.joinDepartmentCancel,
                    label: '取消',
                    variant: PaperButtonVariant.secondary,
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  PaperButton(
                    key: OrganizationKeys.joinDepartmentConfirm,
                    label: '确认加入部门',
                    icon: PaperGlyph.plus,
                    onPressed: _submitting ? null : _confirm,
                  ),
                ],
              ),
              if (_submitting) ...[
                const SizedBox(height: AppSpace.sm),
                Text(
                  '正在加入部门…',
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
    OrgActionResult result;
    try {
      result = await widget.onConfirm();
    } on AppFailure catch (failure) {
      result = OrgActionResult.failed(failure);
    } on Object catch (error) {
      result = OrgActionResult.failed(AppFailure.unknown(cause: error));
    }
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _message = result.failure?.userMessage ?? '操作失败，请重试或刷新后确认最新状态。';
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

/// 新建部门；负责人可暂不指定（管理员/创始人）。
Future<void> showCreateDepartmentDialog(
  BuildContext context,
  AdminOrganizationController controller,
) async {
  final candidates = controller.departmentLeaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '新建部门',
      target: '新建部门。',
      noticeLines: <String>['部门名称必填；负责人可暂不指定，指定时须为部门老总。'],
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
          label: '部门负责人（可留空）',
          candidates: candidates,
          hint: '按姓名选择；可留空',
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

/// 修改部门名称与负责人；负责人可留空。
Future<void> showUpdateDepartmentDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
) async {
  final candidates = controller.departmentLeaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '修改部门',
      target: '修改部门「${department.name}」的名称与负责人。',
      noticeLines: <String>['部门名称必填；负责人可留空，指定时须为部门老总。'],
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
          label: '部门负责人（可留空）',
          candidates: candidates,
          hint: '按姓名选择；可留空',
          initialValue: department.leader?.id ?? '',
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
      message: '删除后，该部门及其下团队将不再显示。用户、任务与日志记录保留。',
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
  final candidates = controller.teamLeaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '新建团队',
      target: '在部门「${department.name}」下新建团队，并任命团队负责人。',
      noticeLines: <String>[
        '团队名称与所属部门必填。',
        '负责人可暂不指定；指定时须先属于「${department.name}」。',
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
          label: '团队负责人（可留空）',
          candidates: candidates,
          hint: '按姓名选择；可留空',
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
      onJoinDepartment: (proposal) => controller.addDepartmentMember(
        DepartmentMemberAddition(
          departmentId: proposal.departmentId,
          userId: proposal.personId,
        ),
        allowExisting: true,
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
  final candidates = controller.teamLeaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '修改团队',
      target: '团队「${team.name}」（归属部门：${department.name}）',
      noticeLines: <String>[
        '团队所属部门不可更改；如需换部门，请新建团队。',
        '负责人可暂不指定；指定时须先属于「${department.name}」。',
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
          hint: '按姓名选择；留空表示暂不指定',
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
      onJoinDepartment: (proposal) => controller.addDepartmentMember(
        DepartmentMemberAddition(
          departmentId: proposal.departmentId,
          userId: proposal.personId,
        ),
        allowExisting: true,
      ),
    ),
  );
}

/// 仅修改团队名称；不包含负责人与所属部门字段。
Future<void> showRenameTeamDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
  OrgTeam team,
) async {
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '修改名称',
      target: '团队「${team.name}」（部门：${department.name}）',
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.text(
          id: OrgFieldIds.name,
          label: '团队名称',
          hint: '例如：后端组',
          initialValue: team.name,
          requiredMessage: OrgValidationMessages.teamNameRequired,
        ),
      ],
      submitLabel: '保存名称',
      onSubmit: (values) => controller.renameTeam(
        TeamRenameDraft(teamId: team.id, name: values[OrgFieldIds.name] ?? ''),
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
      message: '确认删除该团队？删除后不再显示。',
      rules: <String>['成员、用户、任务与日志记录保留。', '团队不会改属其他部门。'],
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
  final candidates = controller.teamLeaderCandidates;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: team.leader == null ? '任命团队负责人' : '更换团队负责人',
      target: '团队「${team.name}」（部门：${department.name}）',
      noticeLines: <String>[
        '当前负责人：${leaderLabel(team.leader)}。',
        '负责人须先属于「${department.name}」；未加入时可使用「加入所属部门」后再次提交。',
        if (candidates.isEmpty) OrgValidationMessages.noCandidateUsers,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.person(
          id: OrgFieldIds.leader,
          label: '团队负责人',
          candidates: candidates,
          hint: '按姓名选择',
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
      onJoinDepartment: (proposal) => controller.addDepartmentMember(
        DepartmentMemberAddition(
          departmentId: proposal.departmentId,
          userId: proposal.personId,
        ),
        allowExisting: true,
      ),
    ),
  );
}

/// 为团队新增成员关系。
Future<void> showAddMemberDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgTeam team, {
  String? preferredUserId,
}) async {
  final candidates = controller.memberCandidatesFor(team);
  final preferred = preferredUserId == null
      ? null
      : candidates.where((person) => person.id == preferredUserId).firstOrNull;
  final department = controller.snapshot?.departmentOfTeam(team.id);
  final departmentName = department?.name ?? team.departmentId;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '添加团队成员',
      target: '团队「${team.name}」（部门：$departmentName）',
      noticeLines: <String>[
        if (candidates.isEmpty) OrgValidationMessages.noTeamMemberCandidates,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.person(
          id: OrgFieldIds.member,
          label: '团队成员',
          candidates: candidates,
          hint: '按姓名选择',
          initialValue: preferred?.id ?? '',
          requiredMessage: OrgValidationMessages.memberRequired,
          emptyMessage: OrgValidationMessages.noTeamMemberCandidates,
          showIdentityFilter: true,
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

/// 为部门新增成员关系（管理员/创始人任意部门；部门老总本人负责部门）。
Future<void> showAddDepartmentMemberDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department, {
  String? preferredUserId,
}) async {
  final candidates = controller.departmentMemberCandidatesFor(department);
  final preferred = preferredUserId == null
      ? null
      : candidates.where((person) => person.id == preferredUserId).firstOrNull;
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationFormDialog(
      peopleRepository: OrganizationPeopleLookupRepository(
        controller.snapshot ?? OrganizationSnapshot.empty,
      ),
      title: '添加部门成员',
      target: '部门「${department.name}」（当前成员 ${department.memberCount} 名）',
      noticeLines: <String>[
        if (candidates.isEmpty)
          OrgValidationMessages.noDepartmentMemberCandidates,
      ],
      fields: <OrgFormFieldSpec>[
        OrgFormFieldSpec.person(
          id: OrgFieldIds.member,
          label: '部门成员',
          candidates: candidates,
          hint: '按姓名选择',
          initialValue: preferred?.id ?? '',
          requiredMessage: OrgValidationMessages.departmentMemberRequired,
          emptyMessage: OrgValidationMessages.noDepartmentMemberCandidates,
          showIdentityFilter: true,
        ),
      ],
      submitLabel: '添加部门成员',
      onSubmit: (values) => controller.addDepartmentMember(
        DepartmentMemberAddition(
          departmentId: department.id,
          userId: values[OrgFieldIds.member] ?? '',
        ),
      ),
    ),
  );
}

/// 移除部门成员关系：明确目标、团队一致性规则与失败后的下一步。
Future<void> showRemoveDepartmentMemberDialog(
  BuildContext context,
  AdminOrganizationController controller,
  OrgDepartment department,
  OrgPerson member,
) async {
  final teamRelations = controller.teamRelationsOfDepartmentMember(
    department.id,
    member.id,
  );
  await showDialog<bool>(
    context: context,
    builder: (_) => OrganizationConfirmDialog(
      title: '移除部门成员',
      target: '人员「${member.displayLabel}」／部门「${department.name}」',
      message: '确认将该人员移出部门？',
      rules: <String>[
        '只影响该人员在这个部门的归属，其它部门不受影响。',
        '不会删除人员或部门。',
        if (teamRelations.isEmpty)
          '该人员目前不在本部门团队中。'
        else
          '该人员仍在以下团队中：${teamRelations.join('、')}。'
              '请先退出这些团队；若仍是团队负责人，请先更换负责人。',
      ],
      confirmLabel: '确认移除',
      danger: true,
      onConfirm: () => controller.removeDepartmentMember(
        DepartmentMemberRemoval(departmentId: department.id, userId: member.id),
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
      target: '人员「${member.displayLabel}」／团队「${team.name}」',
      message: '确认将该人员移出团队？',
      rules: const <String>[
        '只影响该人员在这个团队的成员身份。',
        '不会删除人员或团队，也不会改变其部门归属。',
        '移除后该人员不再显示在本团队中。',
      ],
      confirmLabel: '确认移除',
      danger: true,
      onConfirm: () => controller.removeTeamMember(
        MemberRemoval(teamId: team.id, userId: member.id),
      ),
    ),
  );
}
