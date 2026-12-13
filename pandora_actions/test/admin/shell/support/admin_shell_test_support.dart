// ignore_for_file: prefer_initializing_formals
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_controller.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

/// 管理端会话端口的测试替身。
///
/// 只用于测试：它不访问网络、不实现登录，也不作为生产回退。
/// 生产实现必须由 `frontend--client-entrypoints` 的鉴权适配提供。
class FakeAdminSessionPort implements AdminSessionPort, AdminLogoutPort {
  FakeAdminSessionPort({
    AdminSessionSnapshot? initial,
    this.fieldSessionActive = true,
  }) : _snapshot = ValueNotifier<AdminSessionSnapshot>(
         initial ??
             const AdminSessionSnapshot(
               status: AdminAdmissionStatus.unauthenticated,
             ),
       ),
       adminSessionActive = initial?.isAdmitted ?? false;

  final ValueNotifier<AdminSessionSnapshot> _snapshot;

  /// 管理端登录态（本规格要求：只在服务端拒绝准入时被清除）。
  bool adminSessionActive;

  /// 员工端会话（本规格要求：不因管理端降级而退出）。
  bool fieldSessionActive;

  int clearAdminSessionCalls = 0;
  int reportAdmissionDeniedCalls = 0;
  int refreshAdmissionCalls = 0;
  int logoutCalls = 0;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  void emit(AdminSessionSnapshot value) => _snapshot.value = value;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async {
    refreshAdmissionCalls += 1;
    return _snapshot.value;
  }

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    reportAdmissionDeniedCalls += 1;
    _snapshot.value = AdminSessionSnapshot.deniedBy(
      reason,
      principal: _snapshot.value.principal,
    );
  }

  @override
  Future<void> clearAdminSession() async {
    clearAdminSessionCalls += 1;
    adminSessionActive = false;
    _snapshot.value = AdminSessionSnapshot.signedOut;
  }

  /// 模拟真实端口的用户主动退出：只清管理端会话，员工端保持不变。
  @override
  Future<bool> logout() async {
    logoutCalls += 1;
    adminSessionActive = false;
    _snapshot.value = AdminSessionSnapshot.signedOut;
    return true;
  }
}

/// 已通过管理端准入的会话。
FakeAdminSessionPort admittedSession({
  AdminPosition position = AdminPosition.administrator,
  String displayName = '管理员甲',
  String userId = 'u-admin-1',
}) {
  return FakeAdminSessionPort(
    initial: AdminSessionSnapshot(
      status: AdminAdmissionStatus.admitted,
      principal: AdminPrincipal(
        userId: userId,
        displayName: displayName,
        position: position,
      ),
    ),
  );
}

/// 测试页面：显示自身标签与当前会话职位（证明会话上下文可达工作区内的页面）。
class ShellTestPage extends StatelessWidget {
  const ShellTestPage({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final position = AdminSessionScope.sessionOf(context)
        ?.snapshot
        .value
        .principal
        ?.position;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label),
        if (position != null) Text('职位：${position.label}'),
      ],
    );
  }
}

/// 覆盖全部业务路由的测试页面绑定。
AdminPageBindings shellTestBindings() {
  return AdminPageBindings(
    home: (context, state) => const ShellTestPage(label: '测试页面：首页'),
    customerImport: (context, state) => const ShellTestPage(label: '测试页面：客户导入'),
    taskHistory: (context, state) => const ShellTestPage(label: '测试页面：任务历史'),
    personnel: (context, state) => const ShellTestPage(label: '测试页面：人员'),
    organization: (context, state) => const ShellTestPage(label: '测试页面：组织'),
    goals: (context, state) => const ShellTestPage(label: '测试页面：目标'),
    goalArchive: (context, state) => const ShellTestPage(label: '测试页面：归档目标'),
    audit: (context, state) => const ShellTestPage(label: '测试页面：系统日志'),
  );
}

/// Controlled preparation for AdminApp/route tests that do not exercise the
/// real font/static queue. Gate tests use it to drive loading/error/ready.
class FakeAdminWorkspacePreparation extends ChangeNotifier
    implements AdminWorkspacePreparation {
  FakeAdminWorkspacePreparation({
    bool ready = true,
    Object? error,
    Future<void> Function()? onRetry,
  }) : _ready = ready,
       _error = error,
       _onRetry = onRetry;

  bool _ready;
  Object? _error;
  bool _preparing = false;
  int ensureCalls = 0;
  int retryCalls = 0;
  int markRequiredCalls = 0;
  bool? lastPageVisible;
  bool? lastSaveData;
  final Future<void> Function()? _onRetry;

  @override
  bool get isReady => _ready;

  @override
  bool get isPreparing => _preparing;

  @override
  Object? get error => _error;

  @override
  Future<void> ensurePrepared() async {
    ensureCalls += 1;
    if (_ready) return;
    _preparing = true;
    notifyListeners();
  }

  @override
  Future<void> retry() async {
    retryCalls += 1;
    _error = null;
    if (_onRetry != null) {
      await _onRetry();
    } else {
      setReady(true);
    }
  }

  @override
  void markRequired() {
    markRequiredCalls += 1;
  }

  @override
  void setPageVisible(bool visible) {
    lastPageVisible = visible;
  }

  @override
  void setSaveData(bool saveData) {
    lastSaveData = saveData;
  }

  void setReady(bool ready) {
    _ready = ready;
    _preparing = false;
    _error = null;
    notifyListeners();
  }

  void fail(Object error) {
    _ready = false;
    _preparing = false;
    _error = error;
    notifyListeners();
  }
}

///
/// key 由会话与初始地址派生：同一测试内换会话或换地址时重建应用根状态，
/// 避免复用上一次的路由与准入守卫。
Future<void> pumpAdminApp(
  WidgetTester tester, {
  required AdminSessionPort session,
  AdminPageBindings? bindings,
  AdminLoginPageBuilder? loginBuilder,
  String initialLocation = '/',
  FakeAdminWorkspacePreparation? preparation,
}) async {
  await tester.pumpWidget(
    AdminApp(
      key: ValueKey<String>(
        'admin-app-${identityHashCode(session)}-$initialLocation',
      ),
      session: session,
      bindings: bindings ?? shellTestBindings(),
      loginBuilder: loginBuilder,
      initialLocation: initialLocation,
      preparation: preparation ?? FakeAdminWorkspacePreparation(),
    ),
  );
  await tester.pumpAndSettle();
}

/// 启动应用并返回工作区内页面的 [BuildContext]（用于读取会话 scope）。
Future<BuildContext> pumpAdminAppAndCaptureContext(
  WidgetTester tester, {
  required AdminSessionPort session,
  AdminPageBindings? bindings,
  String initialLocation = '/',
}) async {
  await pumpAdminApp(
    tester,
    session: session,
    bindings: bindings,
    initialLocation: initialLocation,
  );
  return tester.element(find.byType(ShellTestPage).first);
}

/// 把鼠标指针移到目标控件中心，触发悬停。
Future<TestGesture> hoverOver(WidgetTester tester, Finder finder) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  return gesture;
}

/// 读取控件占用矩形。
Rect rectOf(WidgetTester tester, Finder finder) => tester.getRect(finder);
