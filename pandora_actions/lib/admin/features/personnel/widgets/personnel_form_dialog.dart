import 'personnel_confirm_dialog.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../contract_file_picker.dart';
import '../employee_contract_controller.dart';
import '../employee_contract_models.dart';
import '../personnel_form_controller.dart';
import '../personnel_models.dart';
import '../personnel_validation.dart';
import 'employee_contract_attachment_preview.dart';

/// 打开人员表单（新增 / 变更资料）。
///
/// 表单内**不存在新密码字段**：新建人员的初始密码由系统生成并一次性交付，
/// 重置密码是独立授权动作，资料编辑不改写密码。
Future<PersonnelFormResult?> showPersonnelFormDialog(
  BuildContext context, {
  required PersonnelFormController controller,
  VoidCallback? onOpenOrganization,
  Future<EmployeeContractFilePick?> Function()? onPickPdf,
}) {
  return showDialog<PersonnelFormResult>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) => _PersonnelFormDialog(
      controller: controller,
      onOpenOrganization: onOpenOrganization,
      onPickPdf: onPickPdf ?? pickPdfFile,
    ),
  );
}

class _PersonnelFormDialog extends StatefulWidget {
  const _PersonnelFormDialog({
    required this.controller,
    this.onOpenOrganization,
    required this.onPickPdf,
  });

  final VoidCallback? onOpenOrganization;
  final Future<EmployeeContractFilePick?> Function() onPickPdf;

  final PersonnelFormController controller;

  @override
  State<_PersonnelFormDialog> createState() => _PersonnelFormDialogState();
}

class _PersonnelFormDialogState extends State<_PersonnelFormDialog> {
  late final TextEditingController _username = TextEditingController(
    text: widget.controller.values.username,
  );
  late final TextEditingController _name = TextEditingController(
    text: widget.controller.values.name,
  );
  late final TextEditingController _idCard = TextEditingController(
    text: widget.controller.values.idCard,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.controller.values.email,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.controller.values.phone,
  );
  late final TextEditingController _contractNo = TextEditingController(
    text: widget.controller.contractDraft.contractNo,
  );
  late final TextEditingController _contractSalary = TextEditingController(
    text: widget.controller.contractDraft.salary,
  );
  bool _previewOpen = false;
  final ValueNotifier<Route<void>?> _previewRoute = ValueNotifier<Route<void>?>(
    null,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncTextControllers);
    _syncTextControllers();
  }

  void _syncTextControllers() {
    void sync(TextEditingController c, String value) {
      if (c.text != value) c.text = value;
    }

    final controller = widget.controller;
    sync(_username, controller.values.username);
    sync(_name, controller.values.name);
    sync(_idCard, controller.values.idCard);
    sync(_email, controller.values.email);
    sync(_phone, controller.values.phone);
    if (controller.mode == PersonnelFormMode.create) {
      sync(_contractNo, controller.contractDraft.contractNo);
      sync(_contractSalary, controller.contractDraft.salary);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncTextControllers);
    final route = _previewRoute.value;
    _previewRoute.value = null;
    if (route != null) {
      // 所属表单可能正由 Navigator 销毁，下一帧精确移除其预览。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator!.removeRoute(route);
      });
    }
    _previewRoute.dispose();
    _username.dispose();
    _name.dispose();
    _idCard.dispose();
    _email.dispose();
    _phone.dispose();
    _contractNo.dispose();
    _contractSalary.dispose();
    super.dispose();
  }

  Future<void> _pickContractFile() async {
    final picked = await widget.onPickPdf();
    if (picked == null || !mounted) return;
    await widget.controller.selectContractFile(
      fileName: picked.fileName,
      bytes: picked.bytes,
    );
  }

  Future<void> _openContractPreview() async {
    if (_previewOpen) return;
    final controller = widget.controller;
    final file = controller.selectedContractFile;
    if (file == null) return;
    _previewOpen = true;
    try {
      await showEmployeeContractAttachmentPreview(
        context,
        file.fileName,
        bytes: file.bytes,
        closeSignal: controller,
        routeRef: _previewRoute,
        isCurrent: () =>
            mounted &&
            identical(widget.controller, controller) &&
            controller.mode == PersonnelFormMode.create &&
            identical(controller.selectedContractFile, file) &&
            controller.attachmentPhase ==
                EmployeeContractAttachmentPhase.uploaded,
      );
    } finally {
      _previewOpen = false;
    }
  }

  Future<void> _submit() async {
    final PersonnelFormResult? result = await widget.controller.submit();
    if (!mounted || result == null) return;
    Navigator.of(context).pop(result);
  }

  Future<void> _reinstateDuplicate() async {
    final person = widget.controller.duplicatePerson;
    if (person == null) return;
    final confirmed = await confirmPersonnelAction(
      context,
      title: '办理复职',
      message: '${person.name} 当前已离职。确认恢复在职、清空组织归属并回到员工池？原密码保持不变。',
      confirmLabel: '确认复职',
    );
    if (!confirmed || !mounted) return;
    final result = await widget.controller.reinstateDuplicate();
    if (result != null && mounted) Navigator.pop(context, result);
  }

  Widget _buildContractAttachment(
    BuildContext context,
    AppTextStyles text,
    AppColors colors,
    PersonnelFormController controller,
  ) {
    final file = controller.selectedContractFile;
    final phase = controller.attachmentPhase;
    final expired = controller.isContractReceiptExpired;
    final attachmentError =
        controller.contractFieldErrors[EmployeeContractField.attachment];
    final canPreview =
        phase == EmployeeContractAttachmentPhase.uploaded && file != null;
    final canRetryUpload =
        file != null &&
        (phase == EmployeeContractAttachmentPhase.failed || expired);
    final canRetryRecognition =
        controller.contractReceipt != null &&
        !expired &&
        controller.recognitionPhase != ContractRecognitionPhase.recognizing &&
        (controller.recognitionPhase == ContractRecognitionPhase.failed ||
            controller.recognitionEmpty);
    final String stateText;
    if (phase == EmployeeContractAttachmentPhase.empty) {
      stateText = '尚未选择合同 PDF';
    } else if (phase == EmployeeContractAttachmentPhase.selected) {
      stateText = '已选择，准备上传';
    } else if (phase == EmployeeContractAttachmentPhase.uploading) {
      stateText = '正在上传合同 PDF…';
    } else if (phase == EmployeeContractAttachmentPhase.uploaded) {
      stateText = expired ? '上传凭据已过期，请重新上传' : '合同 PDF 已上传';
    } else {
      stateText = controller.attachmentError ?? '合同 PDF 上传失败';
    }
    final String recognitionText;
    switch (controller.recognitionPhase) {
      case ContractRecognitionPhase.idle:
        recognitionText = '';
      case ContractRecognitionPhase.recognizing:
        recognitionText = '正在识别合同字段…';
      case ContractRecognitionPhase.succeeded:
        recognitionText = controller.recognitionEmpty
            ? '未识别到可填写字段，可重试或手动填写。'
            : '已识别并预填，请核对后提交。';
      case ContractRecognitionPhase.failed:
        recognitionText = controller.recognitionError ?? '合同识别失败，可重试或手动填写。';
    }
    return Container(
      key: const Key('personnel-form-contract-attachment-state'),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('劳动合同 PDF', style: text.nav),
          const SizedBox(height: AppSpace.xxs),
          if (canPreview)
            TextButton(
              key: const Key('personnel-form-contract-preview'),
              onPressed: () => unawaited(_openContractPreview()),
              child: Text(file.fileName),
            )
          else if (file != null)
            Text(file.fileName, style: text.dense),
          Text(stateText, style: text.dense),
          if (attachmentError != null &&
              phase != EmployeeContractAttachmentPhase.failed)
            Text(
              attachmentError,
              style: text.dense.copyWith(color: colors.danger),
            ),
          if (recognitionText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(
                recognitionText,
                key: const Key('personnel-form-contract-recognition-state'),
                style: text.dense.copyWith(
                  color:
                      controller.recognitionPhase ==
                          ContractRecognitionPhase.failed
                      ? colors.danger
                      : null,
                ),
              ),
            ),
          const SizedBox(height: AppSpace.xs),
          Wrap(
            spacing: AppSpace.sm,
            children: <Widget>[
              PaperButton(
                key: const Key('personnel-form-contract-select-file'),
                label: file == null ? '选择合同 PDF' : '更换合同 PDF',
                variant: PaperButtonVariant.secondary,
                height: 32,
                onPressed: controller.isSubmitting
                    ? null
                    : () => unawaited(_pickContractFile()),
              ),
              if (canRetryUpload)
                PaperButton(
                  key: const Key('personnel-form-contract-retry-upload'),
                  label: '重新上传',
                  variant: PaperButtonVariant.secondary,
                  height: 32,
                  onPressed: controller.isSubmitting
                      ? null
                      : () => unawaited(controller.retryUpload()),
                ),
              if (canRetryRecognition)
                PaperButton(
                  key: const Key('personnel-form-contract-retry-recognition'),
                  label: '重试识别',
                  variant: PaperButtonVariant.secondary,
                  height: 32,
                  onPressed: controller.isSubmitting
                      ? null
                      : () => unawaited(controller.retryRecognition()),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, Widget? child) {
        final PersonnelFormController controller = widget.controller;
        final Personnel? editing = controller.editing;
        final bool submitting = controller.isSubmitting;
        final bool hasExistingIdCard =
            editing != null &&
            PersonnelValidation.normalizeIdCard(editing.idCard).isNotEmpty;

        final Widget dialog = AlertDialog(
          title: Text(controller.mode.title, style: text.section),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (editing != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: Text(
                        '正在变更 ${editing.name}（编号 ${editing.id}）的资料。',
                        style: text.dense,
                      ),
                    ),
                  Text('密码由系统生成。', style: text.dense),
                  const SizedBox(height: AppSpace.sm),
                  if (editing == null) ...<Widget>[
                    PaperTextField(
                      key: const Key('personnel-form-username'),
                      label: '登录名',
                      controller: _username,
                      helperText: '必填，创建后不可改',
                      errorText: controller.fieldError(PersonnelField.username),
                      onChanged: controller.updateUsername,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: AppSpace.formRow),
                  ],
                  if (controller.canEditIdentity)
                    PaperTextField(
                      key: const Key('personnel-form-name'),
                      label: '姓名',
                      controller: _name,
                      helperText: '必填，汉字或间隔号·，最多 32 字',
                      errorText: controller.fieldError(PersonnelField.name),
                      onChanged: controller.updateName,
                      textInputAction: TextInputAction.next,
                    )
                  else
                    _ReadOnlyField(
                      key: const Key('personnel-form-name-readonly'),
                      label: '姓名',
                      value: controller.values.name,
                      hint: '姓名仅管理员可改',
                    ),
                  const SizedBox(height: AppSpace.formRow),
                  if (controller.canEditIdentity)
                    PaperTextField(
                      key: const Key('personnel-form-idcard'),
                      label: '身份证号',
                      controller: _idCard,
                      helperText: editing == null
                          ? '必填，18 位，末位可为 X'
                          : hasExistingIdCard
                          ? '已登记，不可清空，18 位，末位可为 X'
                          : '可留空，填写时须为 18 位，末位可为 X',
                      errorText: controller.fieldError(PersonnelField.idCard),
                      onChanged: controller.updateIdCard,
                      textInputAction: TextInputAction.next,
                    )
                  else
                    _ReadOnlyField(
                      key: const Key('personnel-form-idcard-readonly'),
                      label: '身份证号',
                      value: controller.values.idCard,
                      hint: '身份证号仅管理员可改',
                    ),
                  const SizedBox(height: AppSpace.formRow),
                  _ReadOnlyField(
                    key: const Key('personnel-form-birthday-derived'),
                    label: '生日',
                    value: controller.derivedBirthday == null
                        ? '未推导'
                        : AppDate.dayShort(controller.derivedBirthday!),
                    hint: '由身份证号自动生成',
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperTextField(
                    key: const Key('personnel-form-email'),
                    label: '邮箱',
                    controller: _email,
                    helperText: editing == null
                        ? '可选，如 name@example.com'
                        : '留空保存后清除',
                    errorText: controller.fieldError(PersonnelField.email),
                    onChanged: controller.updateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  InputDecorator(
                    key: const Key('personnel-form-position'),
                    decoration: const InputDecoration(labelText: '职位'),
                    child: Text(controller.values.position?.label ?? '员工'),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  const Text('角色由组织任命决定'),
                  if (widget.onOpenOrganization != null)
                    PaperButton(
                      label: '前往组织页任命',
                      variant: PaperButtonVariant.secondary,
                      onPressed: submitting
                          ? null
                          : () {
                              Navigator.pop(context);
                              widget.onOpenOrganization!();
                            },
                    ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperTextField(
                    key: const Key('personnel-form-phone'),
                    label: '电话号码',
                    controller: _phone,
                    helperText: editing == null
                        ? '可选，11 位中国大陆手机号'
                        : '可选，留空保存后清除，11 位中国大陆手机号',
                    errorText: controller.fieldError(PersonnelField.phone),
                    onChanged: controller.updatePhone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperDropdownField<String>(
                    key: const Key('personnel-form-mbti'),
                    label: editing == null ? 'MBTI（可留空）' : 'MBTI（留空保存后清除）',
                    value: controller.values.mbti?.label ?? '',
                    items: <PaperDropdownItem<String>>[
                      const PaperDropdownItem<String>(value: '', label: '未填写'),
                      for (final MbtiType type in MbtiType.values)
                        PaperDropdownItem<String>(
                          value: type.label,
                          label: type.label,
                        ),
                    ],
                    errorText: controller.fieldError(PersonnelField.mbti),
                    onChanged: (String? raw) {
                      controller.updateMbti(
                        raw == null || raw.isEmpty
                            ? null
                            : MbtiType.tryParse(raw),
                      );
                    },
                  ),
                  if (controller.mode == PersonnelFormMode.create) ...[
                    const SizedBox(height: AppSpace.md),
                    Text('首份劳动合同', style: text.section),
                    const SizedBox(height: AppSpace.xs),
                    _buildContractAttachment(context, text, colors, controller),
                    const SizedBox(height: AppSpace.sm),
                    PaperTextField(
                      key: const Key('personnel-form-contract-no'),
                      label: '合同编号',
                      controller: _contractNo,
                      errorText: controller.contractFieldError(
                        EmployeeContractField.contractNo,
                      ),
                      onChanged: controller.updateContractNo,
                    ),
                    const SizedBox(height: AppSpace.formRow),
                    PaperDropdownField<EmployeeContractTermType>(
                      key: const Key('personnel-form-contract-term-type'),
                      label: '期限类型',
                      value: controller.contractDraft.termType,
                      items: <PaperDropdownItem<EmployeeContractTermType>>[
                        for (final term in EmployeeContractTermType.values)
                          PaperDropdownItem<EmployeeContractTermType>(
                            value: term,
                            label: term.label,
                          ),
                      ],
                      errorText: controller.contractFieldError(
                        EmployeeContractField.termType,
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          controller.updateContractTermType(value);
                        }
                      },
                    ),
                    const SizedBox(height: AppSpace.formRow),
                    PaperDateField(
                      key: const Key('personnel-form-contract-signed-on'),
                      label: '签订日期',
                      date: controller.contractDraft.signedOn,
                      errorText: controller.contractFieldError(
                        EmployeeContractField.signedOn,
                      ),
                      onChanged: controller.updateContractSignedOn,
                    ),
                    const SizedBox(height: AppSpace.formRow),
                    PaperOptionalDateField(
                      key: const Key('personnel-form-contract-starts-on'),
                      label: '开始日期',
                      date: controller.contractDraft.startsOn,
                      errorText: controller.contractFieldError(
                        EmployeeContractField.startsOn,
                      ),
                      onChanged: controller.updateContractStartsOn,
                    ),
                    if (controller.contractDraft.termType ==
                        EmployeeContractTermType.fixed) ...[
                      const SizedBox(height: AppSpace.formRow),
                      PaperOptionalDateField(
                        key: const Key('personnel-form-contract-ends-on'),
                        label: '结束日期',
                        date: controller.contractDraft.endsOn,
                        errorText: controller.contractFieldError(
                          EmployeeContractField.endsOn,
                        ),
                        onChanged: controller.updateContractEndsOn,
                      ),
                    ],
                    const SizedBox(height: AppSpace.formRow),
                    PaperTextField(
                      key: const Key('personnel-form-contract-salary'),
                      label: '月薪（人民币元）',
                      controller: _contractSalary,
                      helperText: '必填，正数，最多 2 位小数',
                      errorText: controller.contractFieldError(
                        EmployeeContractField.salary,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: controller.updateContractSalary,
                    ),
                  ],
                  if (controller.duplicatePerson != null) ...[
                    Text(
                      controller.duplicatePerson!.isDisabled
                          ? '请为其办理复职（已离职）'
                          : '已有此人（仍然在岗）',
                    ),
                    if (controller.duplicatePerson!.isDisabled &&
                        !controller.duplicatePerson!.isRoot)
                      PaperButton(
                        label: '办理复职',
                        variant: PaperButtonVariant.secondary,
                        onPressed: submitting ? null : _reinstateDuplicate,
                      ),
                  ],
                  if (controller.submitError != null) ...<Widget>[
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      controller.submitError!,
                      style: text.dense.copyWith(color: colors.danger),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            PaperButton(
              label: '取消',
              variant: PaperButtonVariant.secondary,
              onPressed: submitting ? null : () => Navigator.of(context).pop(),
            ),
            PaperButton(
              label: controller.isEditing ? '保存' : '创建人员',
              icon: controller.isEditing ? PaperGlyph.save : PaperGlyph.plus,
              // 按钮自身显示进度并在提交中忽略重复触发；控制器另有同一动作防重。
              onPressed: _submit,
            ),
          ],
        );

        // 提交中不接受取消，也不接受返回键关闭：新增成功会在下一步一次性交付初始密码，
        // 中途放弃会让该凭据永远无法交付；提交失败时表单保留并可重试。
        //
        // 包裹层必须**始终存在**（只切换 canPop）：按提交状态增删父组件会让整棵子树重建，
        // 提交按钮的进行中状态与输入焦点都会丢失（表现为点了提交却没有进度）。
        return PopScope(canPop: !submitting, child: dialog);
      },
    );
  }
}

/// 身份字段的只读呈现 —— 只有文本，没有输入框，也没有保存入口。
///
/// 非管理员查看档案时，姓名与身份证号用这一形态：规格要求它们「只读文本，
/// 不提供编辑控件」，因此不复用禁用的输入框。
class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final String shown = value.trim().isEmpty ? '未填写' : value.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: text.nav),
          const SizedBox(height: AppSpace.xxs),
          Text(shown, style: text.body),
          const SizedBox(height: AppSpace.xxs),
          Text(hint, style: text.dense.copyWith(color: colors.inkMuted)),
        ],
      ),
    );
  }
}
