import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../personnel_form_controller.dart';
import '../personnel_models.dart';

/// 打开人员表单（新增 / 变更资料）。
///
/// 表单内**不存在新密码字段**：新建人员的初始密码由系统生成并一次性交付，
/// 重置密码是独立授权动作，资料编辑不改写密码。
Future<PersonnelFormResult?> showPersonnelFormDialog(
  BuildContext context, {
  required PersonnelFormController controller,
}) {
  return showDialog<PersonnelFormResult>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) =>
        _PersonnelFormDialog(controller: controller),
  );
}

class _PersonnelFormDialog extends StatefulWidget {
  const _PersonnelFormDialog({required this.controller});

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
  late final TextEditingController _age = TextEditingController(
    text: widget.controller.values.age,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.controller.values.phone,
  );

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final PersonnelFormResult? result = await widget.controller.submit();
    if (!mounted || result == null) return;
    Navigator.of(context).pop(result);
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
                  Text('密码由系统生成，资料编辑不能设置密码。', style: text.dense),
                  const SizedBox(height: AppSpace.sm),
                  if (editing == null) ...<Widget>[
                    PaperTextField(
                      key: const Key('personnel-form-username'),
                      label: '登录名',
                      controller: _username,
                      helperText: '新增人员时必填；登录名是唯一身份，建立后不可改写',
                      errorText: controller.fieldError(PersonnelField.username),
                      onChanged: controller.updateUsername,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: AppSpace.formRow),
                  ],
                  PaperTextField(
                    key: const Key('personnel-form-name'),
                    label: '姓名',
                    controller: _name,
                    helperText: '必填；去除首尾空白后最多 64 个字符',
                    errorText: controller.fieldError(PersonnelField.name),
                    onChanged: controller.updateName,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperTextField(
                    key: const Key('personnel-form-age'),
                    label: '年龄',
                    controller: _age,
                    helperText: editing == null
                        ? '可留空；填写时需为 0–150 的整数'
                        : '可留空，保存时保留原年龄；填写时需为 0–150 的整数',
                    errorText: controller.fieldError(PersonnelField.age),
                    onChanged: controller.updateAge,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperDropdownField<PositionName>(
                    key: const Key('personnel-form-position'),
                    label: '职位',
                    value: controller.values.position,
                    items: <PaperDropdownItem<PositionName>>[
                      for (final PositionName position in PositionName.values)
                        PaperDropdownItem<PositionName>(
                          value: position,
                          label: position.label,
                        ),
                    ],
                    errorText: controller.fieldError(PersonnelField.position),
                    hintText: '请选择职位',
                    onChanged: controller.updatePosition,
                  ),
                  const SizedBox(height: AppSpace.formRow),
                  PaperTextField(
                    key: const Key('personnel-form-phone'),
                    label: '电话号码',
                    controller: _phone,
                    helperText: editing == null
                        ? '可留空；最多 32 个字符，按原样保存，保留前导零与国际区号'
                        : '可留空，保存后清除；最多 32 个字符，保留前导零与国际区号',
                    errorText: controller.fieldError(PersonnelField.phone),
                    onChanged: controller.updatePhone,
                    keyboardType: TextInputType.phone,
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
