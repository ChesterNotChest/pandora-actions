import 'package:flutter/material.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

/// 把日志入口的翻转面状态放进树上。
///
/// 控制器由 `FieldShell` 持有（一个入口一个面状态），翻转控件与两个面共用它。
/// 作用域同时携带**当前面**这个值：两个面的宿主与翻转控件都通过它取面，
/// 因此不需要任何一方去监听控制器 —— 依赖 `InheritedWidget` 的组件天然会在
/// 面变化时重建，既不会漏刷新，也不会在路由被替换（元素已 deactivate）时
/// 对着旧元素 `setState`。
///
/// 没有外壳时（独立 widget 测试）宿主自建一个控制器。
class FieldJournalFaceScope extends InheritedWidget {
  const FieldJournalFaceScope({
    super.key,
    required this.controller,
    required this.face,
    required super.child,
  });

  final JournalFaceController controller;

  /// 当前呈现的面。**必须**参与 [updateShouldNotify]。
  final JournalFace face;

  static FieldJournalFaceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FieldJournalFaceScope>();

  static JournalFaceController? maybeControllerOf(BuildContext context) =>
      maybeOf(context)?.controller;

  static JournalFace? maybeFaceOf(BuildContext context) =>
      maybeOf(context)?.face;

  @override
  bool updateShouldNotify(FieldJournalFaceScope oldWidget) =>
      oldWidget.face != face || !identical(oldWidget.controller, controller);
}

/// 日志入口**两个面**的宿主：同一个入口、两面各自保活。
///
/// 关键点：
///
/// * 翻转**不换路由**。规格要求两面互为同一个入口的两面，并保留各自的草稿、
///   滚动位置与已加载数据（`frontend--field-journal`「从历史列表返回保留草稿」、
///   `frontend--design-language`「刷新保留上下文与未保存编辑」）。若翻转走
///   `context.go` 换路由，另一面的页面 `State` 会被销毁，草稿随之丢失。
///   所以两面放在同一个 `IndexedStack` 里，翻转只改可见的那一个。
/// * **未翻到的一面不构建**：第一次翻过去才建，避免替不可见面读取数据。
/// * **不可见的那一面**拿到 `FieldPageScope(isVisible: false)` 并被
///   `TickerMode(enabled: false)` 停掉动画：不常驻加载态、不发无效请求。
/// * 本组件**只读**面状态（来自 [FieldJournalFaceScope]），不写：写面只有两个
///   来源 —— 用户按翻转控件（`FieldShell`），或深链进入某个面根时由外壳按 URL
///   定面。宿主若在 `didChangeDependencies` 里改共享控制器，会在同一帧内触发
///   祖先 `setState`（构建期报错），并在同一栏内换路由时击中已 deactivate 的
///   旧宿主。
class JournalFacesHost extends StatefulWidget {
  const JournalFacesHost({
    super.key,
    required this.initialFace,
    required this.buildJournal,
    required this.buildPersonalTopTasks,
  });

  /// 没有外壳作用域时的初始面（独立 widget 测试用）。
  ///
  /// 生产路径上面由外壳按位置决定（`/journal` → 日志面，
  /// `/journal/personal-top-tasks` → 个人十大任务面）。
  final JournalFace initialFace;

  /// 日志面的页面构造（由页面槽位提供）。
  final Widget Function() buildJournal;

  /// 个人十大任务面的页面构造（由页面槽位提供）。
  final Widget Function() buildPersonalTopTasks;

  @override
  State<JournalFacesHost> createState() => _JournalFacesHostState();
}

class _JournalFacesHostState extends State<JournalFacesHost> {
  final Map<JournalFace, FieldPageVisibilityController> _visibility =
      <JournalFace, FieldPageVisibilityController>{
        JournalFace.journal: FieldPageVisibilityController(visible: false),
        JournalFace.personalTopTasks: FieldPageVisibilityController(
          visible: false,
        ),
      };

  /// 已经构建过的面；未翻到过的面不构建。
  final Set<JournalFace> _activated = <JournalFace>{};

  JournalFaceController? _owned;

  JournalFaceController get _controller =>
      FieldJournalFaceScope.maybeControllerOf(context) ??
      (_owned ??= JournalFaceController(initial: widget.initialFace));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 读取作用域的面：这里注册的继承依赖会让本组件在面变化时重建。
    _applyFace(FieldJournalFaceScope.maybeFaceOf(context) ?? _controller.value);
  }

  @override
  void dispose() {
    for (final controller in _visibility.values) {
      controller.invalidate('disposed');
      controller.dispose();
    }
    _owned?.dispose();
    super.dispose();
  }

  /// 只在真实的可见性切换时改状态，避免每帧重复通知让页面白白作废读取。
  void _applyFace(JournalFace active) {
    _activated.add(active);
    for (final entry in _visibility.entries) {
      if (entry.key == active) {
        entry.value.markVisible();
      } else {
        entry.value.markHidden();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final JournalFace active =
        FieldJournalFaceScope.maybeFaceOf(context) ?? _controller.value;
    return IndexedStack(
      index: active == JournalFace.journal ? 0 : 1,
      sizing: StackFit.expand,
      children: <Widget>[
        _faceSlot(JournalFace.journal, active, widget.buildJournal),
        _faceSlot(
          JournalFace.personalTopTasks,
          active,
          widget.buildPersonalTopTasks,
        ),
      ],
    );
  }

  Widget _faceSlot(
    JournalFace face,
    JournalFace active,
    Widget Function() build,
  ) {
    if (!_activated.contains(face)) {
      // 未翻到过的面：不构建页面（连 initState 都不会发生）。
      return const SizedBox.expand();
    }
    final controller = _visibility[face]!;
    final bool visible = face == active;
    return TickerMode(
      enabled: visible,
      child: FieldPageScope(
        controller: controller,
        isVisible: visible,
        child: build(),
      ),
    );
  }
}
