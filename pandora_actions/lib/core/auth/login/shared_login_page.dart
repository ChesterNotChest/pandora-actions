import '../../ui/cheerful_art.dart';
import '../../ui/cheerful_paper.dart';

import 'package:flutter/material.dart';

import '../../errors/app_failure.dart';
import '../../theme/app_theme.dart';
import '../../runtime/runtime_scope.dart';
import '../../ui/paper_ui.dart';
import '../auth_session.dart';
import '../auth_session_controller.dart';

/// 登录界面变体。两端共用同一份实现，只有布局档位与文案不同。
enum LoginVariant {
  /// 员工端：卡片整体下移，上方预留连续品牌留白。
  field,

  /// 管理端：桌面密度，紧凑居中。
  admin,
}

/// 登录界面的稳定 Key，供外壳与测试定位（不依赖文案）。
class LoginKeys {
  const LoginKeys._();

  static const Key card = Key('login.card');
  static const Key brandWhitespace = Key('login.brandWhitespace');
  static const Key usernameField = Key('login.username');
  static const Key passwordField = Key('login.password');
  static const Key submitButton = Key('login.submit');
  static const Key formScroll = Key('login.formScroll');
  static const Key errorRegion = Key('login.error');
  static const Key warningRegion = Key('login.warning');
  static const Key signedInNotice = Key('login.signedInNotice');
}

/// 布局档位（尺寸基线：间距 4/8/12/16/24/32，输入框圆角 12，卡片圆角 20）。
@immutable
class LoginLayoutSpec {
  const LoginLayoutSpec({
    required this.maxCardWidth,
    required this.brandSpaceFactor,
    required this.brandSpaceMax,
    required this.horizontalPadding,
  });

  /// 员工端：常规竖屏下品牌留白约占可用高度的 35%。
  static const LoginLayoutSpec field = LoginLayoutSpec(
    maxCardWidth: 420,
    brandSpaceFactor: 0.35,
    brandSpaceMax: 320,
    horizontalPadding: 24,
  );

  /// 管理端表单留出左右各 24，桌面可用宽度 488。
  static const LoginLayoutSpec admin = LoginLayoutSpec(
    maxCardWidth: 536,
    brandSpaceFactor: 0.06,
    brandSpaceMax: 72,
    horizontalPadding: 24,
  );

  final double maxCardWidth;
  final double brandSpaceFactor;
  final double brandSpaceMax;
  final double horizontalPadding;
}

/// 两端**唯一**的登录界面实现。
///
/// - 账号、密码、登录动作的语义两端一致；
/// - 员工端通过 [LoginVariant.field] 把卡片整体下移并预留上方品牌留白，
///   该留白内不含任何图片、边框或「Logo」占位文字；
/// - 小屏、文字放大或软键盘展开时留白收缩、表单可滚动，
///   错误提示与提交动作始终可达；
/// - 未连接后端时提交后如实报告不可用，绝不自动进入工作区；
/// - 管理端准入不是 `granted` 时不进入工作区，并给出明确文字。
class SharedLoginPage extends StatefulWidget {
  const SharedLoginPage({
    super.key,
    required this.variant,
    this.title,
    this.subtitle,
    this.onAuthenticated,
    this.sessionController,
    this.layoutSpec,
  });

  final LoginVariant variant;

  /// 默认：员工端「登录」、管理端「管理端登录」。
  final String? title;

  final String? subtitle;

  /// 登录成功后的去向由外壳决定（跳转、刷新守卫等）。
  final void Function(AuthSession session)? onAuthenticated;

  /// 省略时取自 [RuntimeScope]；测试可注入显式替身。
  final AuthSessionController? sessionController;

  final LoginLayoutSpec? layoutSpec;

  @override
  State<SharedLoginPage> createState() => _SharedLoginPageState();
}

class _SharedLoginPageState extends State<SharedLoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  AuthSessionController? _controller;
  bool _obscurePassword = true;
  bool _submitting = false;
  AppFailure? _failure;
  AppFailure? _persistenceWarning;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??=
        widget.sessionController ?? RuntimeScope.maybeOf(context)?.session;
  }

  @override
  void didUpdateWidget(covariant SharedLoginPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sessionController, widget.sessionController) &&
        widget.sessionController != null) {
      _controller = widget.sessionController;
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  LoginLayoutSpec get _spec =>
      widget.layoutSpec ??
      (widget.variant == LoginVariant.field
          ? LoginLayoutSpec.field
          : LoginLayoutSpec.admin);

  String get _title =>
      widget.title ?? (widget.variant == LoginVariant.field ? '登录' : '管理端登录');

  /// 提交登录并归一化失败；避免在 try/catch 中重复给同一变量赋值。
  Future<AuthLoginOutcome> _requestLogin(
    AuthSessionController controller,
  ) async {
    try {
      return await controller.login(
        username: _username.text,
        password: _password.text,
      );
    } on Object catch (error, stackTrace) {
      return AuthLoginFailed(AppFailure.from(error, stackTrace));
    }
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    final controller = _controller;
    FocusManager.instance.primaryFocus?.unfocus();

    if (controller == null) {
      // 用户只看普通不可用文案；具体接线原因写入开发记录。
      setState(() {
        _failure = AppFailure.backendUnavailable(
          code: 'RUNTIME_SCOPE_MISSING',
          message: '登录暂时不可用，请稍后重试。',
          developerDetail:
              '缺少 RuntimeScope/AuthSessionController，'
              '入口未按约定注入运行时上下文。',
        );
      });
      return;
    }

    setState(() {
      _submitting = true;
      _failure = null;
      _persistenceWarning = null;
    });

    final outcome = await _requestLogin(controller);
    if (!mounted) {
      return;
    }

    switch (outcome) {
      case AuthLoginSucceeded(:final session, :final persistenceWarning):
        setState(() {
          _submitting = false;
          _failure = null;
          _persistenceWarning = persistenceWarning;
          _password.clear();
        });
        widget.onAuthenticated?.call(session);
      case AuthLoginFailed(:final failure):
        setState(() {
          _submitting = false;
          _failure = failure;
        });
    }
  }

  // 校验只做「必要的输入结构检查」：账号、密码必填。
  // 按 Q-97，未确认的长度、复杂度与密码强度规则不在前端自行阻断，
  // 服务端的字段拒绝会经 AppFailure 如实呈现（fieldName 可用于定位）。
  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return '请输入账号';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return '请输入密码';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final failure =
        _failure ??
        (_controller == null
            ? AppFailure.backendUnavailable(
                code: 'RUNTIME_SCOPE_MISSING',
                message: '登录暂时不可用，请稍后重试。',
                developerDetail:
                    '缺少 RuntimeScope/AuthSessionController，'
                    '入口未按约定注入运行时上下文。',
              )
            : null);

    final colors = AppTheme.colors(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        gradient: colors.pageGradient,
      ),
      child: CheerfulPaper(
        child: Scaffold(
          backgroundColor: widget.variant == LoginVariant.admin
              ? colors.surface
              : CheerfulSkin.enabled(context) || colors.isFieldLight
              ? Colors.transparent
              : Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final media = MediaQuery.of(context);
                final keyboardInset = media.viewInsets.bottom;
                final textScale = media.textScaler.scale(16) / 16;
                final spec = _spec;
                final availableHeight = constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : media.size.height;
                // 小屏 / 文字放大 / 软键盘展开时收缩品牌留白，让表单可滚动。
                if (widget.variant == LoginVariant.admin) {
                  final wide = constraints.maxWidth >= 900 && textScale <= 1.5;
                  final brand = Column(
                    key: LoginKeys.brandWhitespace,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        wide ? 'PANDORA\nACTIONS' : 'PANDORA  /  ACTIONS',
                        style:
                            (wide
                                    ? Theme.of(context).textTheme.headlineMedium
                                    : Theme.of(context).textTheme.labelLarge)
                                ?.copyWith(
                                  height: 1.05,
                                  letterSpacing: wide ? 4 : 2,
                                  fontWeight: FontWeight.w900,
                                ),
                      ),
                      if (wide) Divider(height: 36, color: colors.ink),
                      SizedBox(height: wide ? 8 : 12),
                      Text(
                        '管理后台',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if (wide) ...[
                        const SizedBox(height: 16),
                        Text(
                          '组织、人员、目标与运行记录的统一工作台',
                          style: TextStyle(color: colors.inkMuted),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            for (final swatch in [
                              colors.blueMark,
                              colors.greenMark,
                              colors.ochreMark,
                              colors.violetMark,
                            ])
                              Container(
                                width: 22,
                                height: 5,
                                margin: const EdgeInsets.only(right: 4),
                                color: swatch,
                              ),
                          ],
                        ),
                      ],
                    ],
                  );
                  final form = ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: spec.maxCardWidth),
                    child: _buildCard(context, failure),
                  );
                  return SingleChildScrollView(
                    key: LoginKeys.formScroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: availableHeight),
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(wide ? 48 : 20),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1472),
                            child: wide
                                ? Row(
                                    children: [
                                      Expanded(child: brand),
                                      Container(
                                        height: availableHeight * .85,
                                        width: 1,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 48,
                                        ),
                                        color: colors.rule,
                                      ),
                                      form,
                                    ],
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      brand,
                                      const SizedBox(height: 24),
                                      form,
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  );
                }
                final compact =
                    keyboardInset > 0 ||
                    availableHeight < 560 ||
                    textScale > 1.3;
                final brandSpace = compact
                    ? 24.0
                    : (availableHeight * spec.brandSpaceFactor)
                          .clamp(0.0, spec.brandSpaceMax)
                          .toDouble();

                return SingleChildScrollView(
                  key: LoginKeys.formScroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.only(bottom: keyboardInset),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: availableHeight),
                    child: Column(
                      children: [
                        // 品牌留白：只占位，不含图片、边框、占位文字，
                        // 后续加入品牌标识不改变账号/密码/登录动作的语义。
                        SizedBox(
                          key: LoginKeys.brandWhitespace,
                          height: brandSpace,
                          width: double.infinity,
                          child:
                              widget.variant == LoginVariant.field &&
                                  CheerfulSkin.enabled(context) &&
                                  !compact
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const CheerfulArt(size: Size(192, 144)),
                                      const SizedBox(height: 12),
                                      Text(
                                        '让工作轻松一点',
                                        style: AppTheme.text(context).section,
                                      ),
                                    ],
                                  ),
                                )
                              : null,
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: spec.horizontalPadding,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: spec.maxCardWidth,
                              ),
                              child: _buildCard(context, failure),
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, AppFailure? failure) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // 卡片/按钮/输入框/图标一律使用 core/ui 的共用纸面组件，
    // 本页不复制配色、字级与图标（见 standard--frontend-visual-style）。
    return PaperCard(
      key: LoginKeys.card,
      hairline:
          widget.variant != LoginVariant.admin ||
          !AppTheme.colors(context).isAdminLight,
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _title,
                textAlign: widget.variant == LoginVariant.admin
                    ? TextAlign.start
                    : TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (widget.variant == LoginVariant.admin)
                Divider(height: 28, color: AppTheme.colors(context).hairline),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              PaperTextField(
                key: LoginKeys.usernameField,
                contentPadding: widget.variant == LoginVariant.admin
                    ? const EdgeInsets.symmetric(horizontal: 8, vertical: 7)
                    : null,
                controller: _username,
                focusNode: _usernameFocus,
                enabled: !_submitting,
                label: '账号',
                prefixIcon: const PaperIcon(
                  PaperGlyph.person,
                  semanticLabel: '账号',
                ),
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validateUsername,
                onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
              ),
              const SizedBox(height: 12),
              PaperTextField(
                key: LoginKeys.passwordField,
                contentPadding: widget.variant == LoginVariant.admin
                    ? const EdgeInsets.symmetric(horizontal: 8, vertical: 7)
                    : null,
                controller: _password,
                focusNode: _passwordFocus,
                enabled: !_submitting,
                label: '密码',
                obscureText: _obscurePassword,
                prefixIcon: const PaperIcon(
                  PaperGlyph.lock,
                  semanticLabel: '密码',
                ),
                suffixIcon: IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: EdgeInsets.zero,
                  icon: const PaperIcon(PaperGlyph.visibilityOff),
                  tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
                  onPressed: _submitting
                      ? null
                      : () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                ),
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validatePassword,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (failure != null) ...[
                const SizedBox(height: 12),
                _Notice(
                  key: LoginKeys.errorRegion,
                  glyph: PaperGlyph.warning,
                  text: failure.userMessage,
                  background: scheme.errorContainer,
                  foreground: scheme.onErrorContainer,
                  liveRegion: true,
                ),
              ],
              if (_persistenceWarning != null) ...[
                const SizedBox(height: 12),
                _Notice(
                  key: LoginKeys.warningRegion,
                  glyph: PaperGlyph.info,
                  text: '注意：${_persistenceWarning!.userMessage}',
                  background: scheme.surfaceContainerHighest,
                  foreground: scheme.onSurface,
                ),
              ],
              if (_controller?.isSignedIn ?? false) ...[
                const SizedBox(height: 12),
                _Notice(
                  key: LoginKeys.signedInNotice,
                  glyph: PaperGlyph.person,
                  text:
                      '当前已登录：${_controller!.user?.displayName ?? ''}，'
                      '可切换账号重新登录。',
                  background: scheme.surfaceContainerHighest,
                  foreground: scheme.onSurface,
                ),
              ],
              const SizedBox(height: 24),
              PaperButton(
                key: LoginKeys.submitButton,
                label: '登录',
                expand: true,
                // 传入返回 Future 的动作：按钮自身显示进度并忽略重复提交。
                onPressed: _controller == null ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 页内提示条：始终带文字与图标，不依赖颜色单独表意。
class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.glyph,
    required this.text,
    required this.background,
    required this.foreground,
    this.liveRegion = false,
  });

  final PaperGlyph glyph;
  final String text;
  final Color background;
  final Color foreground;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppTheme.colors(context)
            .panelRadius(BorderRadius.circular(12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PaperIcon(glyph, size: 20, color: foreground, semanticLabel: text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
    if (!liveRegion) {
      return content;
    }
    return Semantics(liveRegion: true, container: true, child: content);
  }
}
