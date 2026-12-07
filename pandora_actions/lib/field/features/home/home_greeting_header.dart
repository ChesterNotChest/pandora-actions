import '../../../core/ui/cheerful_art.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/auth/auth.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';

import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';

import 'home_models.dart';

/// 首页真实会话问候：头像、本人 ID、姓名与业务时段。
///
/// 头像与 ID 是进入现有「我的」的身份入口；姓名问候与右侧铃铛保持独立。
class HomeGreetingHeader extends StatefulWidget {
  const HomeGreetingHeader({
    super.key,
    required this.user,
    required this.clock,
    required this.businessTime,
    this.avatarRepository,
    this.isVisible = true,
    this.trailing,
    this.onOpenProfile,
  });

  final SessionUser? user;
  final FieldHomeClock clock;
  final BusinessTime businessTime;
  final AvatarRepository? avatarRepository;
  final bool isVisible;
  final Widget? trailing;

  /// 头像与本人 ID 的点击入口；为空时仍展示但不可点。
  final VoidCallback? onOpenProfile;

  static const Key nameKey = ValueKey<String>('home-greeting-name');
  static const Key idKey = ValueKey<String>('home-greeting-id');
  static const Key profileEntryKey = ValueKey<String>('home-greeting-profile-entry');

  @override
  State<HomeGreetingHeader> createState() => _HomeGreetingHeaderState();
}

class _HomeGreetingHeaderState extends State<HomeGreetingHeader>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(HomeGreetingHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool timeChanged =
        !identical(widget.clock, oldWidget.clock) ||
        widget.businessTime != oldWidget.businessTime;
    if (timeChanged || (!oldWidget.isVisible && widget.isVisible)) {
      _schedule();
    } else if (oldWidget.isVisible && !widget.isVisible) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isVisible) {
      if (mounted) setState(() {});
      _schedule();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  DateTime get _now => widget.clock.now();

  DateTime get _wallNow => widget.businessTime.toWall(_now);

  _GreetingPeriod get _period => _GreetingPeriod.forHour(_wallNow.hour);

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!mounted || !widget.isVisible) return;
    final DateTime wall = _wallNow;
    final DateTime now = _now;
    final int nextHour = _GreetingPeriod.nextBoundaryHour(wall.hour);
    final DateTime nextWall = nextHour <= wall.hour
        ? DateTime.utc(wall.year, wall.month, wall.day + 1, nextHour)
        : DateTime.utc(wall.year, wall.month, wall.day, nextHour);
    Duration delay = widget.businessTime.toInstant(nextWall).difference(now);
    if (delay <= Duration.zero) delay = const Duration(milliseconds: 1);
    _timer = Timer(delay, () {
      if (!mounted) return;
      setState(() {});
      _schedule();
    });
  }

  @override
  Widget build(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3);
    final SessionUser? user = widget.user;
    final String rawName = _displayName(user);
    final bool hasName = rawName.trim().isNotEmpty;
    final bool hasAvatar = user != null && user.id.trim().isNotEmpty && hasName;
    final String greeting = _period.label;
    final String text = hasName ? '$rawName，$greeting' : '你好';

    return SizedBox(
      height: 84 * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          if (hasAvatar)
            Positioned(
              left: 0,
              top: 0,
              width: 60 * scale,
              height: 84 * scale,
              child: Semantics(
                button: true,
                label: '我的，ID ${user.id}',
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: HomeGreetingHeader.profileEntryKey,
                    onTap: widget.onOpenProfile,
                    borderRadius: BorderRadius.circular(23 * scale),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          left: 0,
                          top: 16 * scale,
                          child: UserAvatar(
                            key: ValueKey<String>(
                              'home-greeting-avatar-${user.id}',
                            ),
                            userId: user.id,
                            name: rawName,
                            radius: 23 * scale,
                            repository: widget.avatarRepository,
                            fallbackBackgroundColor: palette.accent,
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 64 * scale,
                          width: 60 * scale,
                          child: Text(
                            'ID ${user.id}',
                            key: HomeGreetingHeader.idKey,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              height: 1,
                              fontWeight: FontWeight.w400,
                              color: palette.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: hasAvatar ? 61 * scale : 0,
            top: 0,
            right: widget.trailing == null ? 0 : 56 * scale,
            child: Baseline(
              baseline: 46 * scale,
              baselineType: TextBaseline.alphabetic,
              child: Semantics(
                label: text,
                child: Text(
                  text,
                  key: HomeGreetingHeader.nameKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 23,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
          ),
          if (CheerfulSkin.enabled(context) &&
              MediaQuery.sizeOf(context).width >= 350 &&
              scale <= 1.1) ...[
            Positioned(
              left: hasAvatar ? 61 : 0,
              bottom: 2,
              child: const CheerfulArt(size: Size(36, 27), notebook: false),
            ),
            Positioned(
              left: hasAvatar ? 105 : 44,
              right: 56,
              bottom: 8,
              child: Text(
                '今天也从容一点',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.text(context).dense.copyWith(fontSize: 12),
              ),
            ),
          ],
          if (widget.trailing != null)
            Positioned(
              right: 0,
              top: 15 * scale,
              width: 48 * scale,
              height: 48 * scale,
              child: widget.trailing!,
            ),
        ],
      ),
    );
  }

  static String _displayName(SessionUser? user) {
    if (user == null) return '';
    final String display = user.displayName.trim();
    if (display.isNotEmpty) return display;
    return user.username.trim();
  }
}

enum _GreetingPeriod {
  morning('早上好'),
  noon('中午好'),
  afternoon('下午好'),
  evening('晚上好');

  const _GreetingPeriod(this.label);
  final String label;

  static _GreetingPeriod forHour(int hour) {
    if (hour >= 5 && hour < 11) return morning;
    if (hour >= 11 && hour < 13) return noon;
    if (hour >= 13 && hour < 18) return afternoon;
    return evening;
  }

  /// 下一个问候时段边界（业务墙钟小时）。
  static int nextBoundaryHour(int hour) {
    if (hour < 5) return 5;
    if (hour < 11) return 11;
    if (hour < 13) return 13;
    if (hour < 18) return 18;
    return 5;
  }
}
