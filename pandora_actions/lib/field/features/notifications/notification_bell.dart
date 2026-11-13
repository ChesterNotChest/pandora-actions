import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_page_actions.dart';
import '../../navigation/field_page_dependencies.dart';
import '../../navigation/field_page_visibility.dart';
import 'notification_repository.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({
    super.key,
    this.repository,
    this.size = 56,
    this.icon,
  });
  final NotificationRepository? repository;

  /// 可选首页专属图标；null 时保持共享 [PaperIcon] 铃铛。
  final Widget? icon;

  /// 实际盒子/命中尺寸；首页传 48，其他入口默认 56 不变。
  final double size;
  @override
  State<NotificationBell> createState() => NotificationBellState();
}

class NotificationBellState extends State<NotificationBell>
    with WidgetsBindingObserver {
  NotificationRepository? _repo;
  int? _count;
  int _generation = 0;
  bool _visible = false, _loading = false, _failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repo =
        widget.repository ??
        FieldPageDependencies.of(context).dataSources?.notificationRepository;
    final visible =
        FieldPageVisibilityScope.isPageVisible(context) &&
        TickerMode.valuesOf(context).enabled;
    final changed = !identical(repo, _repo);
    if (changed) {
      _repo?.removeListener(_updated);
      _repo = repo;
      _repo?.addListener(_updated);
      _count = null;
      _generation++;
      _loading = false;
    }
    final enter = visible && !_visible;
    _visible = visible;
    if (!visible) {
      _generation++;
      _loading = false;
    }
    if (visible && (enter || changed)) unawaited(refresh(notify: false));
  }

  @override
  void didUpdateWidget(NotificationBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _repo?.removeListener(_updated);
      _repo =
          widget.repository ??
          FieldPageDependencies.of(context).dataSources?.notificationRepository;
      _repo?.addListener(_updated);
      _count = null;
      _generation++;
      _loading = false;
      if (_visible) unawaited(refresh(notify: false));
    }
  }

  void _updated() {
    if (_visible) unawaited(refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _visible) unawaited(refresh());
  }

  Future<void> refresh({bool notify = true}) async {
    if (!_visible || _loading) return;
    final generation = ++_generation;
    _loading = true;
    _failed = false;
    if (notify && mounted) setState(() {});
    try {
      final repo = _repo;
      if (repo == null) throw StateError('unavailable');
      final count = await repo.unreadCount();
      if (!mounted || generation != _generation) return;
      setState(() => _count = count);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repo?.removeListener(_updated);
    _generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final open = FieldPageActions.maybeOf(context)?.openNotifications;
    final label = _failed
        ? '通知数量暂未更新，可下拉刷新'
        : _loading && _count == null
        ? '正在读取未读通知'
        : _count == null
        ? '通知'
        : '通知，$_count 条未读';
    return Semantics(
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IconButton(
                  onPressed: open == null
                      ? null
                      : () async {
                          await open();
                          if (mounted) await refresh();
                        },
                  // 图标与可见小字共用这个 48/56 的盒子。IconButton 默认
                  // 8dp 内边距只给内容留下 32/40dp，首页 48 尺寸下 24dp
                  // 图标加 10dp 小字会溢出 4dp。保留完整命中区与小字，让
                  // 内容使用整个盒子。
                  padding: EdgeInsets.zero,
                  icon: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      widget.icon ??
                          PaperIcon(
                            PaperGlyph.bell,
                            size: widget.size * 26 / 56,
                          ),
                      const SizedBox(height: 1),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: AppDims.iconLabelMaxScale,
                        child: ExcludeSemantics(
                          child: Text(
                            '通知',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text.iconLabel.copyWith(color: colors.ink),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if ((_count ?? 0) > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade700,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _count! > 99 ? '99+' : '$_count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
