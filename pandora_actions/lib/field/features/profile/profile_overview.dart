import 'package:flutter/material.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import '../../../core/ui/cheerful_art.dart';
import 'profile_activity_heatmap.dart';
import 'profile_controller.dart';
import 'profile_models.dart';
import 'profile_widgets.dart';
import '../../style/field_visual_style.dart';
import 'profile_theme_switch.dart';
import '../../navigation/field_page_dependencies.dart';
import '../annotations/tag_management_page.dart';

/// 「我的」页概览：本人身份陈列、修改入口、当月活跃度与工作量、底部退出登录。
///
/// 这是 `/profile` 的正文；页眉在本页为空（不显示栏目名、不放刷新入口），
/// 真实上下文由身份卡（头像标识 + 姓名 + 职位）与月份标签承载。
/// 卡片、按钮、图标、异步区域与文本块全部取自 `core/ui/paper_ui.dart`。
class ProfileOverviewSection extends StatelessWidget {
  const ProfileOverviewSection({
    super.key,
    required this.controller,
    required this.onOpenEdit,
    required this.onOpenPassword,
    required this.onAvatarTap,
    required this.onRetryAvatar,
    this.isSelectingAvatar = false,
    required this.onLogoutPressed,
    required this.onRetryLogout,
    required this.onRetryData,
    required this.onSignIn,
  });

  final FieldProfileController controller;
  final VoidCallback onOpenEdit;
  final VoidCallback onOpenPassword;

  /// 点击「我的」现有头像：选图并立即上传（不是进入资料编辑表单）。
  final VoidCallback onAvatarTap;

  /// 上传失败后的重试入口（重新打开选图）。
  final VoidCallback onRetryAvatar;
  final bool isSelectingAvatar;
  final VoidCallback onLogoutPressed;
  final VoidCallback onRetryLogout;

  /// 数据区失败重试：两个区域共用同一次重新读取（与下拉刷新同一协调）。
  final VoidCallback onRetryData;
  final VoidCallback onSignIn;

  static const Key scrollKey = ValueKey<String>('profile-scroll');
  static const Key editEntryKey = ValueKey<String>('profile-entry-edit');
  static const Key passwordEntryKey = ValueKey<String>(
    'profile-entry-password',
  );
  static const Key avatarKey = ValueKey<String>('profile-avatar');
  static const Key avatarErrorKey = ValueKey<String>('profile-avatar-error');
  static const Key avatarRetryKey = ValueKey<String>('profile-avatar-retry');
  static const Key identityRegionKey = ValueKey<String>(
    'profile-identity-region',
  );
  static const Key statsRegionKey = ValueKey<String>('profile-stats-region');
  static const Key workloadValueKey = ValueKey<String>(
    'profile-workload-value',
  );
  static const Key zeroNoteKey = ValueKey<String>('profile-activity-zero-note');
  static const Key signInKey = ValueKey<String>('profile-sign-in');
  static const Key logoutButtonKey = ValueKey<String>('profile-logout-button');
  static const Key logoutRetryKey = ValueKey<String>('profile-logout-retry');

  @override
  Widget build(BuildContext context) {
    if (controller.isSignedOut) {
      return _signedOut(context);
    }

    return ListView(
      key: scrollKey,
      // 内容不足一屏时也能下拉刷新（刷新手势由 FieldPageFrame 统一接入）。
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        _identityCard(context),
        const SizedBox(height: AppSpace.md),
        _actionsCard(context),
        const SizedBox(height: AppSpace.md),
        _activityCard(context),
        const SizedBox(height: AppSpace.lg),
        _logoutArea(context),
      ],
    );
  }

  /// 退出完成后的兜底呈现：默认由页面跳转登录页，这里保证即使没有路由也不停留
  /// 在「看似已登录」的状态里。
  Widget _signedOut(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return ListView(
      key: scrollKey,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpace.fieldPage),
      children: <Widget>[
        PaperCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const PaperSectionTitle('已退出登录'),
              Text('已退出登录，请重新登录后继续使用。', style: text.body),
              const SizedBox(height: AppSpace.md),
              PaperButton(
                key: signInKey,
                label: '前往登录',
                icon: PaperGlyph.person,
                expand: true,
                onPressed: onSignIn,
                semanticHint: '前往登录页重新登录',
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 把读取阶段映射到公共 [AsyncRegion]。
  ///
  /// - `idle`（不可见 / 尚未读取）不呈现常驻加载态；
  /// - `refreshing` 用 `ready + isRefreshing`（保留旧内容，只给轻量进行中提示）；
  /// - 未认证落到公共的「权限」区域，并额外给「重新登录」动作。
  Widget _region({
    required Key key,
    required ProfileRegionPhase phase,
    required Object? error,
    required VoidCallback onRetry,
    required String loadingLabel,
    required String errorTitle,
    required Widget child,
  }) {
    if (phase == ProfileRegionPhase.idle) return const SizedBox.shrink();

    final bool unauthenticated = phase == ProfileRegionPhase.unauthenticated;
    final AsyncPhase asyncPhase = switch (phase) {
      ProfileRegionPhase.idle => AsyncPhase.loading,
      ProfileRegionPhase.loading => AsyncPhase.loading,
      ProfileRegionPhase.refreshing => AsyncPhase.ready,
      ProfileRegionPhase.ready => AsyncPhase.ready,
      ProfileRegionPhase.failed => AsyncPhase.failed,
      ProfileRegionPhase.denied => AsyncPhase.denied,
      ProfileRegionPhase.unauthenticated => AsyncPhase.denied,
    };
    final String? message = error == null ? null : describeProfileError(error);

    return AsyncRegion(
      key: key,
      phase: asyncPhase,
      isRefreshing: phase == ProfileRegionPhase.refreshing,
      loadingLabel: loadingLabel,
      errorTitle: errorTitle,
      errorMessage: message,
      onRetry: onRetry,
      deniedTitle: unauthenticated ? '登录状态已失效' : '没有访问权限',
      deniedMessage: message,
      deniedAction: unauthenticated
          ? PaperButton(
              label: '重新登录',
              icon: PaperGlyph.lock,
              onPressed: onSignIn,
              semanticHint: '当前会话已失效，前往登录页',
            )
          : null,
      minHeight: 120,
      padding: EdgeInsets.zero,
      child: child,
    );
  }

  Widget _identityCard(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final ProfileUser? user = controller.user;

    return CheerfulPanel(
      style: CheerfulPanelStyle.profileIdentity,
      child: PaperCard(
        child: _region(
          key: identityRegionKey,
          phase: controller.profilePhase,
          error: controller.profileError,
          onRetry: onRetryData,
          loadingLabel: '正在读取本人资料',
          errorTitle: '本人资料读取失败',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  UserAvatar(
                    key: avatarKey,
                    userId: user?.id ?? '',
                    name: user?.name ?? '',
                    radius: 28,
                    onTap: controller.isUploadingAvatar || isSelectingAvatar
                        ? null
                        : onAvatarTap,
                    isUploading:
                        controller.isUploadingAvatar || isSelectingAvatar,
                    previewBytes: controller.avatarPreview,
                    refreshToken: controller.avatarRevision,
                    fallbackTextKey: const ValueKey<String>(
                      'profile-avatar-initial',
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        OverflowText(
                          user?.name ?? '',
                          style: text.section,
                          semanticsLabel: '姓名 ${user?.name ?? '未读取'}',
                        ),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          '点击头像更换，选择后自动上传',
                          key: const ValueKey<String>('profile-avatar-hint'),
                          style: text.dense.copyWith(color: colors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  if (CheerfulSkin.enabled(context) &&
                      MediaQuery.sizeOf(context).width >= 360 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: CheerfulArt(
                        key: ValueKey('cheerful-profile-art'),
                        size: Size(48, 36),
                        notebook: false,
                      ),
                    ),
                ],
              ),
              if (isSelectingAvatar ||
                  controller.isUploadingAvatar) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    isSelectingAvatar ? '正在打开相册' : '正在上传头像',
                    style: text.dense,
                  ),
                ),
              ],
              if (controller.avatarError != null) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                ProfileNotice(
                  key: avatarErrorKey,
                  title: '头像未更新',
                  message: describeProfileError(controller.avatarError!),
                  glyph: PaperGlyph.warning,
                  isError: true,
                  actionLabel: '重新选择',
                  actionKey: avatarRetryKey,
                  onAction: controller.isUploadingAvatar || isSelectingAvatar
                      ? null
                      : onRetryAvatar,
                ),
              ],
              const SizedBox(height: AppSpace.sm),
              Divider(height: AppSpace.md, color: colors.hairline),
              ProfileInfoRow(
                label: '职位',
                value: user?.positionLabel ?? '',
                readOnly: true,
                readOnlyHint: '职位由管理员维护，本人不能修改',
              ),
              ProfileInfoRow(
                label: '在职天数',
                value: user?.employmentDaysLabel ?? '未记录',
                readOnly: true,
                readOnlyHint: '在职天数按账号开通日期自动计算',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionsCard(BuildContext context) {
    return Column(
      children: <Widget>[
        ProfileActionRow(
          key: editEntryKey,
          glyph: PaperGlyph.edit,
          label: '修改个人信息',
          onTap: onOpenEdit,
        ),
        const SizedBox(height: AppSpace.xs),
        ProfileActionRow(
          key: passwordEntryKey,
          glyph: PaperGlyph.lock,
          label: '修改密码',
          onTap: onOpenPassword,
        ),
        if (FieldVisualStyleScope.maybeOf(context) != null) ...[
          const SizedBox(height: AppSpace.xs),
          const ProfileThemeSwitch(),
        ],
        if (isTagFounder(
          FieldPageDependencies.of(context).user?.positionName,
        )) ...[
          const SizedBox(height: AppSpace.xs),
          ProfileActionRow(
            glyph: PaperGlyph.edit,
            label: '标签管理',
            onTap: () => openTagManagement(context),
          ),
        ],
      ],
    );
  }

  Widget _activityCard(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final ProfileMonthlyStats? stats = controller.activity;

    // ready 分支才呈现真实读数；为空时不构造任何数值（失败不显示旧数字）。
    final Widget readyChild = stats == null
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ProfileActivityHeatmap(stats: stats),
              const SizedBox(height: AppSpace.sm),
              _legend(context),
              const SizedBox(height: AppSpace.sm),
              Text(
                '本月已保存 ${stats.activeDayCount} 天（共 ${controller.month.daysInMonth} 天）',
                style: text.body,
              ),
              const SizedBox(height: AppSpace.md),
              const CheerfulPanel(
                style: CheerfulPanelStyle.profileWorkload,
                child: PaperSectionTitle('工作量', illustrated: true),
              ),
              if (!stats.workloadAvailable)
                ReadOnlyText(
                  '本月工作量暂无法统计。',
                  key: workloadValueKey,
                  style: text.body,
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      '${stats.workloadTaskCount}',
                      key: workloadValueKey,
                      style: text.pageTitle,
                    ),
                    const SizedBox(width: AppSpace.xs),
                    // 窄屏（360px）下说明文字换行，不横向溢出。
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                        child: Text('个不同任务', style: text.dense),
                      ),
                    ),
                  ],
                ),
              if (stats.savedDays.isEmpty) ...<Widget>[
                const SizedBox(height: AppSpace.xs),
                ReadOnlyText(
                  stats.workloadAvailable
                      ? '本月还没有保存过日志，因此活跃度与工作量都是 0。'
                      : '本月还没有保存过日志，因此活跃度是 0。',
                  key: zeroNoteKey,
                  style: text.dense,
                ),
              ],
            ],
          );

    return CheerfulPanel(
      style: CheerfulPanelStyle.profileActivity,
      child: PaperCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            PaperSectionTitle(
              '本月活跃度',
              trailing: Text(controller.month.label, style: text.dense),
            ),
            const SizedBox(height: AppSpace.xs),
            _region(
              key: statsRegionKey,
              phase: controller.activityPhase,
              error: controller.activityError,
              onRetry: onRetryData,
              loadingLabel: '正在读取本月统计',
              errorTitle: '本月统计读取失败',
              child: readyChild,
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: colors.butter,
                borderRadius: AppRadius.chipBorder,
                border: Border.all(color: colors.ink, width: AppStroke.hair),
              ),
              child: PaperIcon(PaperGlyph.check, size: 12, color: colors.ink),
            ),
            const SizedBox(width: AppSpace.xxs),
            Text('已保存日志', style: text.dense),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.chipBorder,
                border: Border.all(
                  color: colors.hairline,
                  width: AppStroke.hair,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.xxs),
            Text('未保存日志', style: text.dense),
          ],
        ),
      ],
    );
  }

  Widget _logoutArea(BuildContext context) {
    final bool busy = controller.isLoggingOut;
    final Object? error = controller.logoutError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (controller.logoutPhase == ProfileLogoutPhase.failed &&
            error != null) ...<Widget>[
          ProfileNotice(
            title: '退出未完成',
            message: _logoutFailureMessage(error),
            glyph: PaperGlyph.warning,
            isError: true,
            actionLabel: '重试退出',
            actionKey: logoutRetryKey,
            onAction: busy ? null : onRetryLogout,
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        PaperButton(
          key: logoutButtonKey,
          label: busy ? '正在退出' : '退出登录',
          icon: PaperGlyph.logout,
          variant: PaperButtonVariant.danger,
          expand: true,
          onPressed: busy ? null : onLogoutPressed,
          semanticHint: '退出当前登录账号',
        ),
      ],
    );
  }

  /// 退出失败文案：区分「这次退出没成功、仍是登录状态」与
  /// 「本次会话已失效、但本机登录信息还没清干净」——两者都需要重试，用户无需分辨实现细节。
  String _logoutFailureMessage(Object error) {
    final String reason = describeProfileError(error);
    if (controller.sessionRevoked) {
      return '登录已失效，退出还没有完成：$reason';
    }
    return '退出没有完成，当前仍处于登录状态：$reason';
  }
}
