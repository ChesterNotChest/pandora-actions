import 'package:flutter/material.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

/// 视图栏内页面的返回拦截器。
///
/// 选人/选择任务等页内模式需要先消费系统返回。个人十大任务页是保活宿主里
/// 的页面，不在 go_router 的子路由页里；它的 `PopScope` 无法拦截子路由
/// Navigator 自己的 pop。因此由页面登记「当前能否返回 + 被拦截时做什么」，
/// 子路由页（[FieldCalendarFaceBackGuard]）据此拦截。
class FieldCalendarFaceBackController extends ChangeNotifier {
  bool _canPop = true;
  VoidCallback? _onBlocked;

  bool get canPop => _canPop;
  VoidCallback? get onBlocked => _onBlocked;

  void setHandler({required bool canPop, VoidCallback? onBlocked}) {
    if (_canPop == canPop && _onBlocked == onBlocked) return;
    _canPop = canPop;
    _onBlocked = onBlocked;
    notifyListeners();
  }

  void clearHandler() => setHandler(canPop: true);
}

/// 把 [FieldCalendarFaceBackController] 放进视图栏宿主子树。
class FieldCalendarFaceBackScope
    extends InheritedNotifier<FieldCalendarFaceBackController> {
  const FieldCalendarFaceBackScope({
    super.key,
    required FieldCalendarFaceBackController controller,
    required super.child,
  }) : super(notifier: controller);

  static FieldCalendarFaceBackController? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FieldCalendarFaceBackScope>()
          ?.notifier;
}

/// 子路由页的返回守卫。
///
/// 必须作为 `GoRoute` 的页面（而不是保活宿主里的页面）挂载，才能拦截
/// 内层 Navigator 的系统返回；被拦截时不 pop，转而调用页面登记的取消动作。
class FieldCalendarFaceBackGuard extends StatelessWidget {
  const FieldCalendarFaceBackGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final FieldCalendarFaceBackController? controller =
        FieldCalendarFaceBackScope.maybeOf(context);
    if (controller == null) return child;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) => PopScope<Object?>(
        canPop: controller.canPop,
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (didPop) return;
          controller.onBlocked?.call();
        },
        child: child,
      ),
    );
  }
}

/// 视图栏的保活宿主：日历与个人十大任务共用同一个视图栏 Navigator。
///
/// 为什么需要它：
///
/// * 个人十大任务的 URL 是视图栏内的 `/calendar/personal-top-tasks`，但日历
///   已经选好的月/周/日与日期必须保留；如果返回视图时重建日历页，就会退回今天，
///   违反「返回原日期和视图模式」。
/// * 个人十大任务里尚未保存的名单与顺序必须在「返回视图 → 进日志 → 回视图 →
///   再进十大任务」之后仍存在；若返回动作把页面从路由栈里 pop 掉，页面的
///   `State` 会被销毁，草稿随之丢失。
///
/// 因此两个页面都放在本宿主的 `IndexedStack` 里，只切换可见面；路由只表达
/// 「当前是哪个面」，不决定页面生命周期。返回视图时本宿主仍留在视图栏，
/// 两个 `State` 都保活；旧 `/journal/personal-top-tasks` 重定向到本路由后，
/// 底部栏也仍选中视图。
///
/// `child` 是 go_router 为子路由创建的 Navigator。它不参与画面，但必须留在
/// 树上，系统返回才能从子路由弹回 `/calendar`；本宿主只把它离屏挂载。
class FieldCalendarBranchHost extends StatefulWidget {
  const FieldCalendarBranchHost({
    super.key,
    required this.location,
    required this.buildCalendar,
    required this.buildPersonalTopTasks,
    this.child,
  });

  /// 当前完整路径（由 ShellRoute 的 `state.uri.path` 传入）。
  final String location;

  /// 日历页构造（由页面槽位提供）。
  final Widget Function() buildCalendar;

  /// 个人十大任务页构造（由页面槽位提供）。
  final Widget Function() buildPersonalTopTasks;

  /// 子路由 Navigator；离屏挂载以保留返回栈。
  final Widget? child;

  @override
  State<FieldCalendarBranchHost> createState() =>
      _FieldCalendarBranchHostState();
}

class _FieldCalendarBranchHostState extends State<FieldCalendarBranchHost> {
  /// 日历页先建：进入视图栏时就必须呈现真实日历，之后一直保活。
  late final Widget _calendarPage = widget.buildCalendar();

  /// 十大任务页按需构建：没进入过就不读取名单，也不提前发请求。
  Widget? _personalTopTasksPage;

  final FieldCalendarFaceBackController _backController =
      FieldCalendarFaceBackController();

  bool get _showsPersonalTopTasks =>
      widget.location == FieldRoutes.calendarPersonalTopTasks;

  @override
  void dispose() {
    _backController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_showsPersonalTopTasks) {
      _personalTopTasksPage ??= widget.buildPersonalTopTasks();
    }
    return FieldCalendarFaceBackScope(
      controller: _backController,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          IndexedStack(
            index: _showsPersonalTopTasks ? 1 : 0,
            sizing: StackFit.expand,
            children: <Widget>[
              _calendarPage,
              _personalTopTasksPage ?? const SizedBox.expand(),
            ],
          ),
          // 子路由 Navigator 必须保留在树上：GoRouter.pop / 系统返回依赖它。
          // 它只承载路由标记页与返回守卫，画面由上面的保活宿主提供。
          if (widget.child != null) Offstage(child: widget.child),
        ],
      ),
    );
  }
}
