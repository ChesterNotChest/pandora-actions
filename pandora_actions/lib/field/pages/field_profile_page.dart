import 'package:flutter/material.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/shared/avatar/avatar_picker.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/paper_ui.dart';
import '../features/profile/profile_controller.dart';
import '../features/profile/profile_edit_section.dart';
import '../features/profile/profile_models.dart';
import '../features/profile/profile_overview.dart';
import '../features/profile/profile_password_section.dart';
import '../features/profile/profile_repository.dart';
import '../features/profile/profile_section.dart';
import '../navigation/field_page_dependencies.dart';
import '../navigation/field_page_visibility.dart';
import '../navigation/field_routes.dart';

/// 员工端「我的」页 —— 底部顶层入口 5（`/profile`，owner：frontend--field-navigation）。
///
/// 内容：本人头像标识与资料陈列、修改个人信息入口、修改本人密码入口、当月活跃度
/// 与工作量、内容底部红色「退出登录」（含确认与失败重试）。本轮不设职称与晋升通道。
///
/// 数据边界：页面只依赖注入的应用层端口 [ProfileRepository] / [ProfileSessionPort]。
/// 未显式注入时，会话端口从外壳的 `FieldPageDependencies.profileSession` 解析
/// （真实外壳里是会话控制器上的独立适配器：服务端撤销 + 清本端凭据），
/// 业务数据端口未注入时使用**显式失败**实现——
/// 不返回假数据、不把「没有接口」显示成「没有记录」，也不伪造写入或退出成功。
///
/// 视觉与交互基线全部取自 `core/ui/paper_ui.dart`：`FieldPageFrame`（概览为
/// 24px 紧凑顶部留白、子页为标准页眉 + 统一 `PullToRefresh`）、`PageHeader`
/// （子页返回 + 真实上下文，页眉不放刷新）、`PaperCard` / `PaperButton` /
/// `PaperIcon` / `AsyncRegion` / `PaperTextField` / `ReadOnlyText`。
///
/// 主类可 `const` 构造；`repository` 可选注入，与前端导航 owner 公布的槽位签名一致。
class FieldProfilePage extends StatefulWidget {
  const FieldProfilePage({
    super.key,
    this.repository,
    this.session,
    this.clock,
    this.businessTime,
    this.avatarPicker,
    this.section = ProfileSection.overview,
    this.onSignedOut,
  });

  /// 概览顶部紧凑留白的稳定标识（高度与首页顶部留白一致）。
  static const Key topWhitespaceKey = ValueKey<String>(
    'field-profile-top-whitespace',
  );

  /// 概览顶部紧凑留白高度，与首页一致。
  static const double topWhitespaceHeight = 24;

  /// 应用层数据端口；`null` → 未连接真实后端的显式失败实现。
  final ProfileRepository? repository;

  /// 会话/退出端口；`null` → 从运行时会话解析（外壳的
  /// `FieldPageDependencies.profileSession`，真实外壳里必有其适配器）；
  /// 都没有时才是显式失败实现。
  final ProfileSessionPort? session;

  /// 业务时钟（业务自然月窗口）；测试可注入固定时刻。
  final ProfileClock? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  /// 本地选图端口；测试可注入替身，生产默认使用系统相册/文件选择器。
  final AvatarPicker? avatarPicker;

  /// 初始分区：概览 / 修改个人信息 / 修改密码。
  ///
  /// `frontend--field-navigation` 的 `ProfileSectionResolver` 已把 `/profile/edit`、
  /// `/profile/password` 映射到本参数（`FieldRoutes.profileEdit/profilePassword`）；
  /// 位置变化时同一页面实例随参数切换分区，**不重建页面**（草稿与已读数据保留）。
  final ProfileSection section;

  /// 退出完成（或需要重新登录）后的跳转；`null` → 用 GoRouter 跳 `/login`。
  final void Function(BuildContext context)? onSignedOut;

  @override
  State<FieldProfilePage> createState() => _FieldProfilePageState();
}

class _FieldProfilePageState extends State<FieldProfilePage> {
  late final FieldProfileController _controller;
  late final AvatarPicker _avatarPicker;
  late ProfileSection _section;
  bool? _lastVisible;
  bool _isSelectingAvatar = false;
  Object? _avatarSession;
  Object? Function() _readAvatarSession = () => null;
  int _avatarSessionGeneration = 0;

  /// 当前页面是否在可见范围（同时喂给控制器与页面框架）。
  bool _visible = true;

  /// 运行时会话端口：由外壳的 `FieldPageDependencies` 提供。
  ///
  /// 真实外壳里它是会话控制器上的**独立适配器**（服务端撤销 + 清本端凭据），
  /// 因此退出不是「永远未配置」；显式注入 `session:` 时优先使用注入值。
  ProfileSessionPort? _runtimeSession;

  @override
  void initState() {
    super.initState();
    _section = widget.section;
    _avatarPicker = widget.avatarPicker ?? ImagePickerAvatarPicker();
    _controller = FieldProfileController(
      repository: widget.repository,
      session: widget.session,
      // 延迟解析：首帧之前 didChangeDependencies 已把运行时会话填好，
      // 之后外壳更换会话控制器也能被读到（不缓存旧会话）。
      sessionResolver: () => widget.session ?? _runtimeSession,
      clock:
          widget.clock ??
          ProfileClock.fromEnvironment(time: widget.businessTime),
    );
    if (_section == ProfileSection.edit) _controller.beginEdit();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final FieldPageDependencies dependencies = FieldPageDependencies.of(
      context,
    );
    _runtimeSession = dependencies.profileSession;
    final sessionController = dependencies.sessionController;
    _readAvatarSession = sessionController == null
        ? () => _avatarSession
        : () => sessionController.state.session;
    if (!identical(_avatarSession, dependencies.session)) {
      _avatarSession = dependencies.session;
      _avatarSessionGeneration++;
    }

    final bool visible = FieldPageVisibilityScope.isPageVisible(context);
    _visible = visible;
    if (_lastVisible == visible) return;
    _lastVisible = visible;
    // 构建期间启动读取会引发构建中的 markNeedsBuild，故放到帧后执行。
    // 不可见 → 不发请求且收回加载态；重新可见 → 重新读取（可能已跨月）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.setVisible(visible);
    });
  }

  @override
  void didUpdateWidget(FieldProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 导航 owner 的 ProfileSectionResolver 把 /profile/edit、/profile/password
    // 映射到 section 参数；位置变化时同一页面实例随参数切换分区。
    if (widget.section != oldWidget.section) {
      _applySection(widget.section);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 页内切到某个分区（同一页面实例：控制器、草稿与已读数据都保留）。
  void _applySection(ProfileSection section) {
    if (section == _section) return;
    if (section == ProfileSection.edit) _controller.beginEdit();
    setState(() {
      _section = section;
    });
  }

  void _openSection(ProfileSection section) => _applySection(section);

  /// 返回概览，并让真实子路由的位置一起回到 `/profile`。
  ///
  /// 从控制器的页内入口进入时位置仍是 `/profile`，只切 section 即可；
  /// 从 `/profile/edit`、`/profile/password` 路由进入时则必须同步路由，
  /// 否则画面虽回到概览，地址仍是子分区，下一次返回才会真正离开。
  void _closeSection() {
    final GoRouter? router = GoRouter.maybeOf(context);
    final String path = router?.state.uri.path ?? '';
    if (router != null &&
        (path == FieldRoutes.profileEdit ||
            path == FieldRoutes.profilePassword)) {
      router.go(FieldRoutes.profile);
      return;
    }
    _applySection(ProfileSection.overview);
  }

  /// 退出完成或会话失效后回到登录入口。
  ///
  /// 不在此伪造「已登出」的本地状态：只有控制器确认服务端撤销成功才会走到这里。
  void _goToLogin() {
    final void Function(BuildContext context)? handler = widget.onSignedOut;
    if (handler != null) {
      handler(context);
      return;
    }
    GoRouter.maybeOf(context)?.go(FieldRoutes.login);
  }

  /// 页眉：概览不渲染完整空页眉，只保留与首页一致的 24px 紧凑顶部；
  /// 子页保留返回与真实上下文（本人姓名）。
  PageHeader? _header() {
    switch (_section) {
      case ProfileSection.overview:
        return null;
      case ProfileSection.edit:
      case ProfileSection.password:
        return PageHeader(
          showBack: true,
          contextLabel: _controller.user?.name ?? '本人',
          onBack: _closeSection,
          showActionLabels: true,
        );
    }
  }

  /// 点现有头像：选图后立即上传，失败保留旧头像并可重试。
  Future<void> _pickAvatar() async {
    if (_isSelectingAvatar ||
        _controller.isUploadingAvatar ||
        _controller.isSignedOut) {
      return;
    }
    final int generation = _avatarSessionGeneration;
    final Object? session = _readAvatarSession();
    setState(() => _isSelectingAvatar = true);
    try {
      final PickedAvatar? picked = await _avatarPicker.pick();
      if (picked == null || !_isCurrentAvatarSelection(generation, session)) {
        return;
      }
      setState(() => _isSelectingAvatar = false);
      final bool uploaded = await _controller.uploadAvatar(picked.bytes);
      if (!mounted ||
          !uploaded ||
          !_isCurrentAvatarSelection(generation, session)) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: Text('头像已更新')));
    } catch (error) {
      if (!_isCurrentAvatarSelection(generation, session)) return;
      _controller.reportAvatarSelectionError(
        ProfileFailure(
          ProfileFailureKind.unknown,
          message: describeAvatarPickerError(error),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSelectingAvatar = false);
    }
  }

  bool _isCurrentAvatarSelection(int generation, Object? session) =>
      mounted &&
      generation == _avatarSessionGeneration &&
      identical(session, _readAvatarSession()) &&
      !_controller.isSignedOut;

  /// 点「退出登录」：先确认，确认前不动任何凭据或个人数据缓存。
  Future<void> _requestLogout() async {
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '退出登录？',
      message: '退出后需要重新登录。',
      confirmLabel: '确认退出',
      cancelLabel: '取消',
      danger: true,
    );

    if (!confirmed) return; // 取消：凭据、用户状态与缓存保持原样
    if (!mounted) return;
    await _confirmLogout();
  }

  /// 执行退出（失败重试也走这里；已确认失效的会话不会被重复撤销）。
  Future<void> _confirmLogout() async {
    final bool finished = await _controller.confirmLogout();
    if (!mounted) return;
    if (finished) _goToLogin();
  }

  Future<void> _refresh() => _controller.load(refresh: true);

  @override
  Widget build(BuildContext context) {
    // 改密页没有可重新读取的服务端数据（密码不回显），故不接刷新手势。
    final bool refreshable = _section != ProfileSection.password;
    final bool overview = _section == ProfileSection.overview;

    // 子页按返回键回到概览，而不是把整个页面弹出。
    //
    // 页眉上下文取自已读取的本人姓名；直接深链到 /profile/edit 时首帧
    // 姓名尚未到达，必须在 controller 读取完成后重建页眉，不能只在正文
    // 的 ListenableBuilder 里刷新。否则子页会一直显示「本人」。
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? child) => PopScope<Object?>(
        canPop: _section == ProfileSection.overview,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (didPop) return;
          if (_section != ProfileSection.overview) _closeSection();
        },
        child: FieldPageFrame(
          artMotif: CheerfulMotif.coffee,
          // 概览是顶层入口：不渲染完整空页眉，只在安全区之后保留 24px
          // 紧凑顶部；子页恢复标准 PageHeader（返回 + 本人姓名）。
          showAppBar: !overview,
          header: _header(),
          // 概览是顶层入口，不需要返回导航。
          showBackWhenNoHeader: false,
          isVisible: _visible,
          onRefresh: refreshable ? _refresh : null,
          child: switch (_section) {
            ProfileSection.overview => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(
                  key: FieldProfilePage.topWhitespaceKey,
                  height: FieldProfilePage.topWhitespaceHeight,
                ),
                Expanded(
                  child: ProfileOverviewSection(
                    controller: _controller,
                    onOpenEdit: () => _openSection(ProfileSection.edit),
                    onOpenPassword: () => _openSection(ProfileSection.password),
                    onOpenCustomers: () => context.push(FieldRoutes.customers),
                    onAvatarTap: _pickAvatar,
                    onRetryAvatar: _pickAvatar,
                    isSelectingAvatar: _isSelectingAvatar,
                    onLogoutPressed: () {
                      _requestLogout();
                    },
                    onRetryLogout: () {
                      _confirmLogout();
                    },
                    onRetryData: () {
                      _refresh();
                    },
                    onSignIn: _goToLogin,
                  ),
                ),
              ],
            ),
            // 修改资料页同样可下拉刷新：读取结果不会覆盖未保存草稿。
            ProfileSection.edit => ProfileEditSection(
              controller: _controller,
              onClose: _closeSection,
            ),
            ProfileSection.password => ProfilePasswordSection(
              controller: _controller,
              onClose: _closeSection,
            ),
          },
        ),
      ),
    );
  }
}
