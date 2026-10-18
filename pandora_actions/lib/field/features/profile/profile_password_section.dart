import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'profile_controller.dart';
import 'profile_models.dart';
import 'profile_widgets.dart';

/// 修改本人密码子页（页内子页，路径 `/profile/password` 由 `FieldProfileRoutes` 预留）。
///
/// 约束（frontend--field-profile「提供修改本人密码入口」）：
/// * 只有当前密码 / 新密码 / 确认新密码三个字段，**没有**账号选择控件，也不能指定他人；
/// * 提交时携带当前密码核验；失败如实提示且不改变原密码（口令策略由服务端负责）；
/// * 成功提示已修改，界面不回显密码内容，输入框随即清空。
///
/// 密码内容只在本子页的输入框与提交参数里存在，不进入控制器字段，也不跨子页保留。
/// 字段与按钮取自 `core/ui/paper_ui.dart`（`obscureText` 遮蔽呈现）。
class ProfilePasswordSection extends StatefulWidget {
  const ProfilePasswordSection({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final FieldProfileController controller;
  final VoidCallback onClose;

  static const Key currentFieldKey = ValueKey<String>(
    'profile-password-current',
  );
  static const Key newFieldKey = ValueKey<String>('profile-password-new');
  static const Key confirmFieldKey = ValueKey<String>(
    'profile-password-confirm',
  );
  static const Key submitButtonKey = ValueKey<String>(
    'profile-password-submit',
  );
  static const Key cancelButtonKey = ValueKey<String>(
    'profile-password-cancel',
  );
  static const Key errorKey = ValueKey<String>('profile-password-error');
  static const Key successKey = ValueKey<String>('profile-password-success');
  static const Key reauthRequiredKey = ValueKey<String>(
    'profile-password-reauth-required',
  );

  @override
  State<ProfilePasswordSection> createState() => _ProfilePasswordSectionState();
}

class _ProfilePasswordSectionState extends State<ProfilePasswordSection> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _newPassword = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  final FocusNode _currentFocus = FocusNode();
  final FocusNode _newFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  bool _clearedAfterSuccess = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    // 进入本页时清掉上一次的结果提示（不改动任何密码内容）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.controller.passwordPhase != ProfileSubmitPhase.submitting) {
        widget.controller.resetPasswordResult();
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _current.dispose();
    _newPassword.dispose();
    _confirm.dispose();
    _currentFocus.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final ProfileSubmitPhase phase = widget.controller.passwordPhase;
    if (phase == ProfileSubmitPhase.succeeded && !_clearedAfterSuccess) {
      _clearedAfterSuccess = true;
      // 成功后立即清空输入：界面不留密码内容。
      _current.clear();
      _newPassword.clear();
      _confirm.clear();
      return;
    }
    if (phase == ProfileSubmitPhase.idle) {
      _clearedAfterSuccess = false;
    }
  }

  Future<void> _submit() async {
    final ProfilePasswordDraft draft = ProfilePasswordDraft(
      currentPassword: _current.text,
      newPassword: _newPassword.text,
      confirmPassword: _confirm.text,
    );
    final bool ok = await widget.controller.changeOwnPassword(draft);
    if (!mounted) return;
    if (ok) return;
    _focusFirstInvalid(widget.controller.passwordErrors);
  }

  void _focusFirstInvalid(Map<ProfilePasswordField, String> errors) {
    if (errors.isEmpty) return;
    final Map<ProfilePasswordField, FocusNode> nodes =
        <ProfilePasswordField, FocusNode>{
          ProfilePasswordField.currentPassword: _currentFocus,
          ProfilePasswordField.newPassword: _newFocus,
          ProfilePasswordField.confirmPassword: _confirmFocus,
        };
    for (final ProfilePasswordField field in ProfilePasswordField.values) {
      if (!errors.containsKey(field)) continue;
      nodes[field]?.requestFocus();
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final FieldProfileController controller = widget.controller;
    final ProfileUser? user = controller.user;
    final bool submitting =
        controller.passwordPhase == ProfileSubmitPhase.submitting;
    final bool reauthRequired = controller.passwordReauthRequired;
    final bool locked = submitting || reauthRequired;
    final Object? error = controller.passwordError;
    final Map<ProfilePasswordField, String> errors = controller.passwordErrors;

    return ListView(
      key: const ValueKey<String>('profile-password-scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        const PaperSectionTitle('修改密码'),
        Text('需要输入当前密码核验；只能修改本人密码。', style: text.dense),
        const SizedBox(height: AppSpace.md),
        PaperCard(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: ProfileInfoRow(
            label: '当前账号',
            value: user?.name ?? '本人',
            readOnly: true,
            readOnlyHint: '只能修改当前登录账号的密码',
          ),
        ),
        const SizedBox(height: AppSpace.md),
        PaperTextField(
          key: ProfilePasswordSection.currentFieldKey,
          controller: _current,
          focusNode: _currentFocus,
          enabled: !locked,
          label: '当前密码',
          helperText: '用于核验是本人操作',
          errorText: errors[ProfilePasswordField.currentPassword],
          obscureText: true,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => _newFocus.requestFocus(),
        ),
        const SizedBox(height: AppSpace.formRow),
        PaperTextField(
          key: ProfilePasswordSection.newFieldKey,
          controller: _newPassword,
          focusNode: _newFocus,
          enabled: !locked,
          label: '新密码',
          helperText: '修改成功后旧密码立即失效',
          errorText: errors[ProfilePasswordField.newPassword],
          obscureText: true,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
        ),
        const SizedBox(height: AppSpace.formRow),
        PaperTextField(
          key: ProfilePasswordSection.confirmFieldKey,
          controller: _confirm,
          focusNode: _confirmFocus,
          enabled: !locked,
          label: '确认新密码',
          helperText: '两次输入需一致',
          errorText: errors[ProfilePasswordField.confirmPassword],
          obscureText: true,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) {
            if (!locked) _submit();
          },
        ),
        const SizedBox(height: AppSpace.md),
        if (error != null) ...<Widget>[
          ProfileNotice(
            key: ProfilePasswordSection.errorKey,
            title: _failureTitle(error),
            message: _failureMessage(error),
            glyph: PaperGlyph.warning,
            isError: true,
          ),
          const SizedBox(height: AppSpace.md),
        ],
        if (controller.passwordPhase ==
            ProfileSubmitPhase.succeeded) ...<Widget>[
          if (reauthRequired)
            const ProfileNotice(
              key: ProfilePasswordSection.reauthRequiredKey,
              title: '密码已修改，请重新登录',
              message: '密码已经修改成功，但本机会话未能自动退出。请使用新密码重新登录。',
              glyph: PaperGlyph.warning,
              isError: true,
            )
          else
            const ProfileNotice(
              key: ProfilePasswordSection.successKey,
              message: '密码已修改，请使用新密码登录。',
              glyph: PaperGlyph.check,
            ),
          const SizedBox(height: AppSpace.md),
        ],
        PaperButton(
          key: ProfilePasswordSection.submitButtonKey,
          label: '确认修改',
          icon: PaperGlyph.lock,
          expand: true,
          // onPressed 返回 Future → 提交中显示进度并忽略重复提交（控制器同样拒绝并发）。
          onPressed: locked
              ? null
              : () async {
                  await _submit();
                },
          semanticHint: '核验当前密码后修改本人密码',
        ),
        const SizedBox(height: AppSpace.xs),
        PaperButton(
          key: ProfilePasswordSection.cancelButtonKey,
          label: '返回',
          variant: PaperButtonVariant.secondary,
          expand: true,
          onPressed: submitting ? null : widget.onClose,
          semanticHint: '返回我的页概览',
        ),
        const SizedBox(height: AppSpace.xs),
        Text('输入的密码不会显示在界面上。', style: text.dense),
      ],
    );
  }

  bool _isCurrentPasswordRejected(Object? error) =>
      error is ProfileFailure &&
      error.kind == ProfileFailureKind.unauthenticated &&
      error.fieldErrors.isEmpty;

  String _failureTitle(Object error) =>
      _isCurrentPasswordRejected(error) ? '当前密码核验失败' : '修改密码失败';

  /// 失败文案按**是否已知密码未变**区分，不把不确定说成已确认：
  /// 明确被拒 = 密码未变；网络/未知结果 = 未确认，需要用户自行用原密码确认。
  String _failureMessage(Object error) {
    final String reason = describeProfileError(error);
    final ProfileFailureKind? kind = error is ProfileFailure
        ? error.kind
        : null;
    final bool passwordUnchanged =
        kind == ProfileFailureKind.unauthenticated ||
        kind == ProfileFailureKind.validation ||
        kind == ProfileFailureKind.conflict ||
        kind == ProfileFailureKind.forbidden ||
        kind == ProfileFailureKind.notFound ||
        kind == ProfileFailureKind.rateLimited;
    if (passwordUnchanged) {
      return '原密码未变更，可以修正后重试：$reason';
    }
    return '暂时无法确认是否修改成功，请稍后重试；如需登录，请先用原密码确认。$reason';
  }
}
