import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'load_coordinator.dart';
import 'cheerful_art.dart';
import 'cheerful_paper.dart';
import 'page_header.dart';
import 'pull_to_refresh.dart';
import 'refresh_control.dart';

/// 员工端页面框架 —— 页眉 + 统一下拉刷新 + 纸面底色。
///
/// 页面只负责提供业务内容与数据读取：
/// - 刷新阈值、拉动/释放/进行中反馈全部来自 [PullToRefresh]；
/// - 数据区失败重试通过 [retry] 复用同一加载协调，不叠加第二个刷新容器；
/// - 页面不可见（或被路由遮挡）时不请求、不呈现加载态；
/// - 主题切换只更新视觉，不重置当前页面、所选日期、已加载内容或未保存编辑
///   （框架不持有这些状态，故不会因重建而丢失）。
class FieldPageFrame extends StatefulWidget {
  const FieldPageFrame({
    super.key,
    this.header,
    required this.child,
    this.onRefresh,
    this.refreshController,
    this.isVisible = true,
    this.keepAlive = true,
    this.padding,
    this.safeArea = true,
    this.resizeToAvoidBottomInset = true,
    this.backgroundColor,
    this.backgroundGradient,
    this.onVisibilityChanged,
    this.showBackWhenNoHeader = true,
    this.showAppBar = true,
    this.artMotif = CheerfulMotif.cat,
  }) : assert(
         showAppBar || header == null,
         'showAppBar=false 时不接受 PageHeader；无页眉页面由内容自行提供顶部留白。',
       );

  final PageHeader? header;

  /// 是否渲染标准 [PageHeader]。默认 `true`，其他页面不受影响。
  ///
  /// 明确批准的无页眉页面（当前仅首页）可设为 `false`：不生成
  /// `Scaffold.appBar`，但仍保留安全区、下拉刷新、可见性/生命周期与
  /// [KeepAlive] —— 只是把顶部空间交给页面自己的紧凑操作区。
  final bool showAppBar;
  final Widget child;
  final CheerfulMotif artMotif;

  /// 真实刷新动作；为 `null` 时不虚构刷新请求（纯静态说明页不接刷新）。
  final Future<void> Function()? onRefresh;

  final RefreshController? refreshController;

  /// 页面是否在可见范围；被路由遮挡时由本框架自动置为不可见。
  final bool isVisible;

  final bool keepAlive;

  final EdgeInsetsGeometry? padding;
  final bool safeArea;
  final bool resizeToAvoidBottomInset;
  final Color? backgroundColor;

  /// 可选页面背景渐变；为 null 时保持原有员工端浅色 `pageGradient` / 纸面色。
  final Gradient? backgroundGradient;

  /// 可见性变化（供页面把分页/轮询一并停掉）。
  final ValueChanged<bool>? onVisibilityChanged;

  /// 没有显式页眉时是否显示返回导航。
  ///
  /// 默认情况下页眉区域**始终保留**：该参数为 `false` 时仍创建空
  /// [PageHeader]，只是不显示返回；它不用于移除页眉。只有在明确的
  /// [showAppBar] = `false` 页面例外中才会没有 `Scaffold.appBar`。
  final bool showBackWhenNoHeader;

  @override
  State<FieldPageFrame> createState() => FieldPageFrameState();
}

class FieldPageFrameState extends State<FieldPageFrame>
    with WidgetsBindingObserver {
  RefreshController? _ownedController;

  /// 路由遮挡状态（`TickerMode`）：被详情等新路由覆盖时为 false。
  bool _routeVisible = true;

  /// 应用前后台状态：后台为 false，恢复前台为 true。
  ///
  /// 与 [_routeVisible] 分开维护：恢复前台不能把「仍被路由遮挡」的页面
  /// 误报为可见，否则页面会在被遮挡时重启轮询/请求。
  bool _appForeground = true;

  /// 最近一次**已经通知出去**的可见性；用于去重，避免同值反复回调。
  bool? _reportedVisible;

  /// 已排队的可见性通知（帧末统一派发）。
  bool _notificationScheduled = false;

  /// 框架自身判定：应用在前台且当前路由未被遮挡。
  bool get _frameVisible => _appForeground && _routeVisible;

  /// 当前实际可见性 = 页面声明 ∧ 应用前后台 ∧ 路由遮挡。
  bool get isVisible => widget.isVisible && _frameVisible;

  RefreshController get refreshController =>
      widget.refreshController ?? (_ownedController ??= RefreshController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 启动时可能已处于后台（例如从通知直接构建页面），按真实状态初始化，
    // 不把「默认 true」当成前台。
    final AppLifecycleState? state = WidgetsBinding.instance.lifecycleState;
    _appForeground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // TickerMode 关闭 = 该路由被遮挡：不请求、不呈现加载态。
    // 用非废弃的 valuesOf（of 在本 SDK 已标记废弃）。
    _setRouteVisible(TickerMode.valuesOf(context).enabled);
    // 挂载后先如实上报一次当前可见性（去重，同值不会重复通知）。
    _scheduleVisibilityNotification();
  }

  @override
  void didUpdateWidget(FieldPageFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      _scheduleVisibilityNotification();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // 只恢复前台状态，不动路由遮挡：详情仍在前时 TickerMode 仍是关闭的，
        // 交给 didChangeDependencies 在真正回到该路由时再解除遮挡。
        _setAppForeground(true);
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _setAppForeground(false);
    }
  }

  /// 应用前后台变化：与路由遮挡分开，最终可见性取两者交集。
  void _setAppForeground(bool value) {
    if (_appForeground == value) return;
    _appForeground = value;
    if (mounted) setState(() {});
    _scheduleVisibilityNotification();
  }

  /// 路由遮挡变化（`TickerMode` 开关）。
  ///
  /// **通知必须推到帧末**：本方法会在 `didChangeDependencies`（即 build 阶段）里被调用，
  /// 此时同步回调页面会让页面监听者（如 `FieldHomeController.setVisible` →
  /// `ChangeNotifier.notifyListeners` → `AnimatedBuilder` 的 `setState`）在 build 期间
  /// 标记需要重建，框架直接抛
  /// `setState() or markNeedsBuild() called during build`。
  /// 自身状态仍立即更新（`setState` 在 build 阶段标记自己是合法的）。
  void _setRouteVisible(bool value) {
    if (_routeVisible == value) return;
    _routeVisible = value;
    if (mounted) setState(() {});
    _scheduleVisibilityNotification();
  }

  /// 把「当前可见性」派发给页面，但只在帧末、且只在值真的变化时。
  void _scheduleVisibilityNotification() {
    if (widget.onVisibilityChanged == null) return;
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notificationScheduled = false;
      if (!mounted) return;
      final bool current = isVisible;
      if (_reportedVisible == current) return;
      _reportedVisible = current;
      widget.onVisibilityChanged?.call(current);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ownedController?.dispose();
    super.dispose();
  }

  /// 数据区重试：与下拉刷新复用同一加载协调。
  Future<void> retry() async {
    if (!isVisible) return;
    await refreshController.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final bool showAppBar = widget.showAppBar;

    Widget body = widget.child;
    if (widget.padding != null) {
      body = Padding(padding: widget.padding!, child: body);
    }
    if (widget.safeArea) {
      // 有页眉时页眉自己消费状态栏；无页眉的首页由正文 SafeArea 消费顶部
      // 安全区，不能因为去掉 appBar 就把内容顶到状态栏下面。
      body = SafeArea(top: !showAppBar, child: body);
    }

    final Widget refreshed = widget.onRefresh == null
        ? body
        : PullToRefresh(
            controller: refreshController,
            onRefresh: widget.onRefresh,
            isVisible: isVisible,
            semanticsLabel: '下拉刷新',
            backgroundColor:
                CheerfulSkin.enabled(context) ||
                    widget.backgroundGradient != null
                ? Colors.transparent
                : null,
            child: body,
          );

    // 默认页眉是员工页面结构的固定部分：即使没有上下文/动作，也保留真实
    // PageHeader 区域（标准高度），只按 [showBackWhenNoHeader] 决定返回。
    // 只有页面显式声明 [showAppBar] = false（当前仅首页）才移除 appBar；
    // 刷新、SafeArea、可见性与生命周期仍由本框架继续承载。
    final PageHeader? header = showAppBar
        ? (widget.header ?? PageHeader(showBack: widget.showBackWhenNoHeader))
        : null;

    final Gradient? gradient =
        widget.backgroundGradient ??
        (colors.isFieldLight && widget.backgroundColor == null
            ? colors.pageGradient
            : null);
    return CheerfulArtScope(
      motif: widget.artMotif,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? colors.paper,
          gradient: gradient,
        ),
        child: CheerfulPaper(
          child: Scaffold(
            backgroundColor: CheerfulSkin.enabled(context) || gradient != null
                ? Colors.transparent
                : widget.backgroundColor ?? colors.paper,
            resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
            // 页眉无底部分割线、无投影，与正文自然衔接。
            appBar: header,
            body: KeepAlive(keepAlive: widget.keepAlive, child: refreshed),
          ),
        ),
      ),
    );
  }
}

/// 是否保活的轻量包装（`AutomaticKeepAliveClientMixin` 的等价显式形式）。
class KeepAlive extends StatefulWidget {
  const KeepAlive({super.key, required this.keepAlive, required this.child});

  final bool keepAlive;
  final Widget child;

  @override
  State<KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.keepAlive;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// 把「数据区重试」接到当前页面的刷新协调上。
///
/// 失败重试属于错误恢复，不因页眉不放刷新按钮而删除；
/// 它和下拉刷新是同一套加载协调的两个入口，不叠加请求。
class DataRetryScope extends InheritedWidget {
  const DataRetryScope({super.key, required this.retry, required super.child});

  final Future<void> Function() retry;

  static Future<void> Function()? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DataRetryScope>()?.retry;

  @override
  bool updateShouldNotify(DataRetryScope oldWidget) => oldWidget.retry != retry;
}

/// 便捷：读取当前页面的加载协调（页面自建时也可自行持有）。
LoadCoordinator? loadCoordinatorOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<LoadScope>()?.coordinator;

/// 向外提供加载协调，供子区域复用同一请求合并与作废语义。
class LoadScope extends InheritedWidget {
  const LoadScope({super.key, required this.coordinator, required super.child});

  final LoadCoordinator coordinator;

  static LoadCoordinator? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LoadScope>()?.coordinator;

  @override
  bool updateShouldNotify(LoadScope oldWidget) =>
      oldWidget.coordinator != coordinator;
}

/// 便捷：把 [Duration] 描述为「读取超时」提示文字。
String describeLoadError(Object? error) {
  if (error is LoadTimeout) return '读取超时，请重试';
  if (error is LoadCancelled) return error.reason;
  if (error == null) return '';
  return error.toString();
}
