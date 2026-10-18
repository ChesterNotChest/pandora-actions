import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'profile_controller.dart';
import 'profile_models.dart';
import 'profile_widgets.dart';

/// 修改个人信息子页（页内子页，路径 `/profile/edit` 由 `FieldProfileRoutes` 预留）。
///
/// 只能改姓名、年龄、电话号码与 MBTI：用户标识与职位名显示为只读
/// （Q-94 临时边界 —— 本人资料路径不得改变权限来源，也不由页面代替服务端校验）。
///
/// 草稿保存在 [FieldProfileController] 上：刷新、切回概览再回来都不丢未保存输入。
/// 字段与按钮取自 `core/ui/paper_ui.dart`；校验由控制器单点负责，失败时给出字段
/// 文字并聚焦首个出错字段（不静默失败）。
class ProfileEditSection extends StatefulWidget {
  const ProfileEditSection({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final FieldProfileController controller;
  final VoidCallback onClose;

  static const Key nameFieldKey = ValueKey<String>('profile-field-name');
  static const Key ageFieldKey = ValueKey<String>('profile-field-age');
  static const Key phoneFieldKey = ValueKey<String>('profile-field-phone');
  static const Key mbtiFieldKey = ValueKey<String>('profile-field-mbti');
  static const Key saveButtonKey = ValueKey<String>('profile-save-button');
  static const Key discardButtonKey = ValueKey<String>(
    'profile-discard-button',
  );
  static const Key saveErrorKey = ValueKey<String>('profile-save-error');
  static const Key saveSuccessKey = ValueKey<String>('profile-save-success');

  @override
  State<ProfileEditSection> createState() => _ProfileEditSectionState();
}

class _ProfileEditSectionState extends State<ProfileEditSection> {
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _phone;
  late final TextEditingController _mbti;

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _ageFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _mbtiFocus = FocusNode();

  /// 把服务端确认值写回输入框时抑制反向同步，避免自触发循环。
  bool _syncing = false;

  /// 本次保存结果是否已写回输入框。
  bool _appliedSaveResult = false;

  @override
  void initState() {
    super.initState();
    final ProfileDraft draft = widget.controller.draft;
    _name = TextEditingController(text: draft.name);
    _age = TextEditingController(text: draft.ageText);
    _phone = TextEditingController(text: draft.phone);
    _mbti = TextEditingController(text: draft.mbti);
    for (final TextEditingController controller in <TextEditingController>[
      _name,
      _age,
      _phone,
      _mbti,
    ]) {
      controller.addListener(_pushDraft);
    }
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    _mbti.dispose();
    _nameFocus.dispose();
    _ageFocus.dispose();
    _phoneFocus.dispose();
    _mbtiFocus.dispose();
    super.dispose();
  }

  /// 每次**内容**变化都同步到控制器草稿：草稿因此能在刷新与子页切换后保留。
  ///
  /// 输入框 controller 在光标/选择变化时也会通知，这里按值判等跳过，
  /// 避免把刚得到的失败提示与字段错误清掉（控制器侧也做同样判等）。
  void _pushDraft() {
    if (_syncing) return;
    final ProfileDraft next = ProfileDraft(
      name: _name.text,
      ageText: _age.text,
      phone: _phone.text,
      mbti: _mbti.text,
    );
    if (next == widget.controller.draft) return;
    widget.controller.updateDraft(next);
  }

  void _onControllerChanged() {
    final FieldProfileController controller = widget.controller;
    if (controller.savePhase == ProfileSubmitPhase.submitting) return;

    if (controller.savePhase == ProfileSubmitPhase.succeeded &&
        !_appliedSaveResult) {
      _appliedSaveResult = true;
      _applyDraft(controller.draft);
      return;
    }

    if (controller.savePhase == ProfileSubmitPhase.idle) {
      _appliedSaveResult = false;
      // 草稿被外部放弃（放弃修改 / 拉到新资料）时，把字段同步回服务端值。
      if (!controller.hasDraft) _applyDraft(controller.draft);
    }
  }

  void _applyDraft(ProfileDraft draft) {
    _syncing = true;
    _name.text = draft.name;
    _age.text = draft.ageText;
    _phone.text = draft.phone;
    _mbti.text = draft.mbti;
    _syncing = false;
  }

  Future<void> _save() async {
    final FieldProfileController controller = widget.controller;
    _pushDraft(); // 确保控制器草稿等于当前输入
    final bool saved = await controller.saveProfile();
    if (!mounted) return;
    if (saved) {
      _appliedSaveResult = true;
      _applyDraft(controller.draft);
      return;
    }
    _focusFirstInvalid(controller.draftErrors);
  }

  void _focusFirstInvalid(Map<ProfileField, String> errors) {
    if (errors.isEmpty) return;
    final Map<ProfileField, FocusNode> nodes = <ProfileField, FocusNode>{
      ProfileField.name: _nameFocus,
      ProfileField.age: _ageFocus,
      ProfileField.phone: _phoneFocus,
      ProfileField.mbti: _mbtiFocus,
    };
    for (final ProfileField field in ProfileField.values) {
      if (!errors.containsKey(field)) continue;
      nodes[field]?.requestFocus();
      return;
    }
  }

  void _discard() {
    widget.controller.discardDraft();
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final FieldProfileController controller = widget.controller;
    final ProfileUser? user = controller.user;
    final bool saving = controller.isSaving;
    final Map<ProfileField, String> errors = controller.draftErrors;
    final Object? saveError = controller.saveError;

    return ListView(
      key: const ValueKey<String>('profile-edit-scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        const PaperSectionTitle('修改个人信息'),
        Text('可以修改姓名、年龄、电话号码与 MBTI。', style: text.dense),
        const SizedBox(height: AppSpace.md),
        PaperCard(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ProfileInfoRow(
                label: '用户标识',
                value: user?.id ?? '尚未读取',
                readOnly: true,
                readOnlyHint: '用户标识由系统维护，本人不能修改',
              ),
              ProfileInfoRow(
                label: '职位',
                value: user?.positionLabel ?? '尚未读取',
                readOnly: true,
                readOnlyHint: '职位由管理员维护，本人不能修改',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        PaperTextField(
          key: ProfileEditSection.nameFieldKey,
          controller: _name,
          focusNode: _nameFocus,
          enabled: !saving,
          label: '姓名',
          helperText: '必填',
          errorText: errors[ProfileField.name],
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => _ageFocus.requestFocus(),
        ),
        const SizedBox(height: AppSpace.formRow),
        PaperTextField(
          key: ProfileEditSection.ageFieldKey,
          controller: _age,
          focusNode: _ageFocus,
          enabled: !saving,
          label: '年龄',
          helperText: '可留空；填写时为整数',
          errorText: errors[ProfileField.age],
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
        ),
        const SizedBox(height: AppSpace.formRow),
        PaperTextField(
          key: ProfileEditSection.phoneFieldKey,
          controller: _phone,
          focusNode: _phoneFocus,
          enabled: !saving,
          label: '电话号码',
          helperText: '按文本保存，保留前导零与国际区号',
          errorText: errors[ProfileField.phone],
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => _mbtiFocus.requestFocus(),
        ),
        const SizedBox(height: AppSpace.formRow),
        PaperTextField(
          key: ProfileEditSection.mbtiFieldKey,
          controller: _mbti,
          focusNode: _mbtiFocus,
          enabled: !saving,
          label: 'MBTI',
          helperText: '16 型之一，如 INTJ；可留空',
          errorText: errors[ProfileField.mbti],
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) {
            if (!saving) _save();
          },
        ),
        const SizedBox(height: AppSpace.md),
        if (saveError != null) ...<Widget>[
          ProfileNotice(
            key: ProfileEditSection.saveErrorKey,
            title: '保存失败',
            message: describeProfileError(saveError),
            glyph: PaperGlyph.warning,
            isError: true,
          ),
          const SizedBox(height: AppSpace.md),
        ],
        if (controller.savePhase == ProfileSubmitPhase.succeeded) ...<Widget>[
          const ProfileNotice(
            key: ProfileEditSection.saveSuccessKey,
            message: '个人信息已保存。',
            glyph: PaperGlyph.check,
          ),
          const SizedBox(height: AppSpace.md),
        ],
        PaperButton(
          key: ProfileEditSection.saveButtonKey,
          label: '保存',
          icon: PaperGlyph.save,
          expand: true,
          // onPressed 返回 Future → 提交中显示进度并忽略重复提交（控制器同样拒绝并发）。
          onPressed: _save,
          semanticHint: '保存姓名、年龄、电话号码与 MBTI',
        ),
        const SizedBox(height: AppSpace.xs),
        PaperButton(
          key: ProfileEditSection.discardButtonKey,
          label: '放弃修改',
          variant: PaperButtonVariant.secondary,
          expand: true,
          onPressed: saving ? null : _discard,
          semanticHint: '放弃未保存的修改并返回',
        ),
        const SizedBox(height: AppSpace.xs),
        Text('用户标识与职位由管理员维护。', style: text.dense),
      ],
    );
  }
}
