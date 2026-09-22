/// 管理端**每一个可点的东西**都点一遍，并核对着登记表里写的那件事是否真的
/// 发生了。机制与口径见 test/support/tappables.dart 的文件头 —— 本文件只放
/// 「有哪些界面、每个界面上有哪些控件、点了之后应当发生什么」。
///
/// ## 一个界面 = 一个 [Screen]
///
/// 不只是「一个页面」：同一个页面在不同状态下摆出的控件不同（取数失败时多一个
/// 「重试」），同一条链路走到的那一层弹窗也是独立的一层（弹窗自己那一层的
/// 控件点不到下层页面去）。所以界面的切法是「此刻能点到的那一组控件」。
///
/// 管理端的页面都在 `AdminPageScaffold` 下自成一层，唯一的例外是「外壳 +
/// 首页」：左侧导航不属于任何一页，故它和它默认显示的首页合成一个界面，
/// 由**真入口** `AdminApp` 挂起来（而不是直接挂 `AdminDashboardPage`）。
///
/// ## 视口
///
/// 管理端是桌面界面：手机竖屏量不出侧栏，宽表也会被压成横向滚动 ——
/// 而横向滚动意味着「操作」那一列被推出视口、里面的按钮枚举不到
/// （tappables.dart 的 `expectFitsViewport` 会就此报错）。故一律用桌面视口。
///
/// ## 有些控件要先把界面填好才点得动
///
/// 「保存」这类控件，点下去的后果取决于表单里填了什么。为了断言那条**真的
/// 会发生**的路径（发出请求、弹窗关闭、提示出现），[Screen.open] 里会把表单
/// 先填成登记表假定的样子 —— 比如「录入人员」弹窗里先把登录名与口令打进去。
/// 每次点按都从 `open` 重来，故每条登记项看到的初态完全一样。
library;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/pages/dashboard_page.dart';
import 'package:pandora_actions/admin/pages/login_page.dart';
import 'package:pandora_actions/admin/pages/org_page.dart';
import 'package:pandora_actions/admin/pages/tasks_page.dart';
import 'package:pandora_actions/admin/pages/users_page.dart';

import 'support/admin_server.dart';
import 'support/fake_api.dart';
import 'support/tappables.dart';

/// 桌面视口（逻辑像素 = 物理像素）。侧栏要 `>= 820` 才展开成带文字的那一版，
/// 窄了会收成图标、导航项的名字就只剩 tooltip，标识随之全变。
const Size _viewport = Size(1440, 1000);

/// 任务管理页用的视口：四条任务卡片竖着排下来比一屏高。
const Size _taskViewport = Size(1440, 1400);

void main() {
  // 会话恢复读的是安全存储；没有假实现时那次读取会抛、被吞掉。默认给空的，
  // 需要「已登录」的界面自己往里放令牌。
  setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

  _loginScreens();
  _shellScreens();
  _userScreens();
  _orgScreens();
  _taskScreens();
}

// ── 开界面用的几块料 ──────────────────────────────────────────────

/// 以管理员身份进一个页面。
///
/// 走的是真登录（POST /api/auth/login）而不是往会话里塞一个假用户：页面判
/// 权限看的是 `user.position`，而「谁登录了」正是这条链路该负责的事。
///
/// 页面自己**不带** `Scaffold` —— 真实应用里那层骨架由 `AdminShell` 提供
/// （`AdminPageScaffold` 只是标题行 + 主体）。直接挂一个裸页面，里面的
/// `TextField`、`InkWell` 会因为没有 `Material` 祖先而断言失败，故这里补上
/// 等价的一层：`Scaffold(body: 页面)`。
Screen _page(
  String id,
  Widget Function() build, {
  FakeApi Function()? api,
  Future<void> Function(WidgetTester tester)? after,
  Size size = _viewport,
}) =>
    Screen(
      id: id,
      api: api ?? () => FakeApi(fallback: adminHandler()),
      open: (tester, session) async {
        await signInAsAdmin(session);
        await pumpPage(tester, session, Scaffold(body: build()),
            size: size, devicePixelRatio: 1);
        if (after != null) await after(tester);
      },
    );

/// 按标识点一下 —— 只给 [Screen.open] 里「走到这一层」用。
///
/// 登记表里的点按由 coverScreen 自己完成，那里点的必然是登记过的那个控件；
/// 这里点的是「为了走到某层弹窗」的过路动作，故按标识现查，查不到就报错
/// 并把手边有哪些控件列出来。
Future<void> _tapId(WidgetTester tester, String id) async {
  final found = enumerateControls(tester);
  final control = found[id];
  if (control == null) {
    throw StateError('这一步要点「$id」，但页面上没有它。此刻有：'
        '${found.keys.join('、')}');
  }
  await tapControl(tester, control);
}

/// 往标着 [label] 的输入框里打字。
///
/// 不用「第几个 TextField」这种数数法：对话框里的输入框位置常变，而标签是
/// 稳定的（`InputDecorator` 把 labelText 画成 TextField 子树里的一个文本）。
Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.ancestor(
    of: find.text(label),
    matching: find.byType(TextField),
  );
  if (field.evaluate().isEmpty) {
    throw StateError('要往「$label」里打字，但页面上没有这个输入框。'
        '此刻页面上的字：${visibleTexts(tester).join(' / ')}');
  }
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

/// 某个标着 [label] 的输入框里此刻的字。
///
/// 表单回填得对不对只能这么读：输入框里的内容是 `EditableText`，不是 `Text`，
/// `textOnTop` 找不到它（弹窗又把下层页面挡掉了，页面上的字也读不着）。
String _fieldText(WidgetTester tester, String label) {
  final field = find.ancestor(
    of: find.text(label),
    matching: find.byType(TextField),
  );
  if (field.evaluate().isEmpty) {
    throw StateError('页面上没有标着「$label」的输入框。'
        '此刻页面上的字：${visibleTexts(tester).join(' / ')}');
  }
  final editable = find.descendant(of: field, matching: find.byType(EditableText));
  return tester.widget<EditableText>(editable.first).controller.text;
}

/// 点开下拉框后选某一项 —— 下拉框自己那一层登记项之外的过路动作。
Future<void> _pickFromMenu(WidgetTester tester, String item) async {
  final option = find.text(item);
  if (option.evaluate().isEmpty) {
    throw StateError('下拉菜单里没有「$item」。'
        '此刻页面上的字：${visibleTexts(tester).join(' / ')}');
  }
  await tester.tap(option.last);
  await tester.pumpAndSettle();
}

/// 断言此刻没有弹窗开着。
///
/// 「弹窗关没关」不能靠找某句文案：页面上有表格，表格的表头与弹窗里的字段名
/// 往往是同一个词（人员管理的表头就有「登录名」），弹窗关掉之后那句话仍然在。
/// 故直接看还有没有 `AlertDialog`。
void _expectNoDialog(WidgetTester tester) =>
    expect(find.byType(AlertDialog), findsNothing, reason: '弹窗没关');

/// 挑人弹层里某个人那一行的勾选态。
///
/// 弹层（`UserPicker`）里的一行就是一个 `CheckboxListTile`，标题是人名；
/// 「点一下之后勾上没有」只能这样读 —— 界面上没有别的痕迹。
CheckboxListTile _pickerTile(WidgetTester tester, String name) =>
    tester.widget<CheckboxListTile>(
      find.byWidgetPredicate((widget) =>
          widget is CheckboxListTile &&
          widget.title is Text &&
          (widget.title as Text).data == name),
    );

/// 断言行数提示 —— 「共几条，当前显示几条」就是列表页对「筛没筛对」的唯一交代。
void _expectCount(String text) => expect(textOnTop(text), findsOneWidget,
    reason: '页面上没有「$text」');

/// 断言行内控件的选中态。FilterChip 的选中态只有 `selected` 一个去处，
/// 界面上看不出差别，故直接读控件。
void _expectChip(WidgetTester tester, String label, {required bool selected}) {
  final chip = tester.widget<FilterChip>(
    find.byWidgetPredicate((widget) =>
        widget is FilterChip &&
        widget.label is Text &&
        (widget.label as Text).data == label),
  );
  expect(chip.selected, selected, reason: '「$label」的选中态不对');
}

/// 走真入口：`AdminApp` 自己建会话、自己恢复。要先把令牌放进假存储，
/// 否则恢复完是未登录，redirect 会把人送到登录页。
Future<void> _openAdminApp(WidgetTester tester, {String at = '/'}) async {
  FlutterSecureStorage.setMockInitialValues(<String, String>{
    'pandora.token': 'tok-admin',
  });
  tester.view.physicalSize = _viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AdminApp(initialLocation: at));
  await tester.pumpAndSettle();
}

// ── 登录页 ───────────────────────────────────────────────────────

void _loginScreens() {
  final page = Screen(
    id: '管理端登录页 · 口令正确',
    api: () => FakeApi(fallback: adminHandler()),
    open: (tester, session) async {
      await pumpPage(tester, session, const AdminLoginPage(),
          size: _viewport, devicePixelRatio: 1);
      await _type(tester, '用户名', 'wangwu');
      await _type(tester, '口令', 'gradient');
    },
  );
  coverScreen(page, <Coverage>[
    Coverage('登录', '把填的这两个值送 POST /api/auth/login，成功后会话里就有令牌了',
        (c) async {
      final call = c.api.lastCall('POST', '/api/auth/login');
      expect(call, isNotNull, reason: '没发出登录请求');
      expect(call!['username'], 'wangwu');
      expect(call['password'], 'gradient');
      expect(c.session.isLoggedIn, isTrue);
      expect(c.session.user?.position, '管理员');
    }),
  ]);

  final wrong = Screen(
    id: '管理端登录页 · 口令不对',
    api: () => FakeApi(
      fallback: adminHandler(overrides: {
        'POST /api/auth/login': failJson(401, '用户名或口令不正确'),
      }),
    ),
    open: (tester, session) async {
      await pumpPage(tester, session, const AdminLoginPage(),
          size: _viewport, devicePixelRatio: 1);
      await _type(tester, '用户名', 'wangwu');
      await _type(tester, '口令', '猜的');
    },
  );
  coverScreen(wrong, <Coverage>[
    Coverage('登录', '服务端拒绝时留在登录页并给出错误文案，会话仍是未登录', (c) async {
      expect(textOnTop('登录失败'), findsOneWidget,
          reason: '没有把失败说出来');
      expect(c.session.isLoggedIn, isFalse);
      // 口令错与「服务端说的那句话」不是一回事，见报告里的不一致一条：
      // Session.login 拿不到非 2xx 的错误体，故界面上一律是「登录失败」。
      expect(textOnTop('用户名或口令不正确'), findsNothing);
    }),
  ]);
}

// ── 外壳与首页 ───────────────────────────────────────────────────

void _shellScreens() {
  final shell = Screen(
    id: '管理端外壳与首页',
    api: () => FakeApi(fallback: adminHandler()),
    open: (tester, session) async => _openAdminApp(tester, at: '/'),
  );
  coverScreen(shell, <Coverage>[
    Coverage('首页', '它已经是当前页，点它停在首页（跳转能力由同排另三格覆盖）',
        (c) async {
      expect(textOnTop('全公司当前的事实：任务、人员与组织的规模。'), findsOneWidget);
    }),
    Coverage('人员管理', '切到人员管理页', (c) async {
      _expectCount('共 3 人，当前显示 3 人');
    }),
    Coverage('组织架构', '切到组织架构页', (c) async {
      expect(textOnTop('树的上下级来自人员、部门与团队三者的关系，不来自「部门包含团队」。'),
          findsOneWidget);
    }),
    Coverage('任务管理', '切到任务管理页', (c) async {
      _expectCount('共 4 条，当前显示 4 条');
    }),
    Coverage('退出登录', '会话清空、redirect 把人送回登录页', (c) async {
      expect(textOnTop('登录'), findsOneWidget, reason: '没回到登录页');
      expect(textOnTop('全公司当前的事实：任务、人员与组织的规模。'), findsNothing);
    }),
    Coverage('刷新', '再取一次统计（这一版的数字由接口给，不自己算）', (c) async {
      expect(c.api.count('GET', '/api/meta/admin-stats'), 2);
    }),
    Coverage('去人员管理', '走 context.go 切到 /users', (c) async {
      _expectCount('共 3 人，当前显示 3 人');
    }),
    Coverage('去任务管理', '走 context.go 切到 /tasks', (c) async {
      _expectCount('共 4 条，当前显示 4 条');
    }),
    Coverage('去看组织架构', '走 context.go 切到 /org', (c) async {
      expect(textOnTop('树的上下级来自人员、部门与团队三者的关系，不来自「部门包含团队」。'),
          findsOneWidget);
    }),
  ]);

  final fail = Screen(
    id: '首页 · 取数失败',
    api: () {
      var attempts = 0;
      return FakeApi(fallback: adminHandler())
        ..on('GET', '/api/meta/admin-stats', (call) {
          attempts++;
          return attempts == 1
              ? failJson(500, '取统计时服务端出错')
              : okJson(adminStatsJson());
        });
    },
    open: (tester, session) async {
      await signInAsAdmin(session);
      await pumpPage(tester, session, const Scaffold(body: AdminDashboardPage()),
          size: _viewport, devicePixelRatio: 1);
    },
  );
  coverScreen(fail, <Coverage>[
    Coverage('重试', '把统计重新取一次，取到了就换成六张卡片', (c) async {
      expect(textOnTop('取统计时服务端出错'), findsNothing);
      expect(textOnTop('任务总数'), findsOneWidget);
      expect(c.api.count('GET', '/api/meta/admin-stats'), 2);
    }),
    Coverage('刷新', '同样重新取一次，失败态随之消失', (c) async {
      expect(textOnTop('任务总数'), findsOneWidget);
      expect(c.api.count('GET', '/api/meta/admin-stats'), 2);
    }),
  ]);
}

// ── 人员管理 ─────────────────────────────────────────────────────

void _userScreens() {
  final page = _page('人员管理页', () => const AdminUsersPage());
  coverScreen(page, <Coverage>[
    Coverage('刷新', '重新取一次名单（五路并发里名单那一路重发）', (c) async {
      expect(c.api.count('GET', '/api/users'), 2);
    }),
    Coverage('录入人员', '弹出入职表单', (c) async {
      expect(textOnTop('录入人员'), findsOneWidget);
      expect(textOnTop('登录名'), findsOneWidget);
    }),
    Coverage('全部', '职位名筛选：这里选「研发工程师」后只剩两个人', (c) async {
      await _pickFromMenu(c.tester, '研发工程师');
      _expectCount('共 3 人，当前显示 2 人');
    }),
    Coverage('含离职', '勾上之后连已离职的一起取（并把自己画成选中态）', (c) async {
      _expectChip(c.tester, '含离职', selected: true);
      expect(c.api.count('GET', '/api/users'), 2);
    }),
    Coverage('变更~1', '本人的那一行：弹表单，职位名不可改', (c) async {
      expect(textOnTop('变更人员：王五'), findsOneWidget);
      expect(textOnTop('管理员（本人不可改）'), findsOneWidget);
    }),
    Coverage('技术 · 中级工程师', '逐人改职称：选「技术 · 高级工程师」后送 PUT 并报结果',
        (c) async {
      await _pickFromMenu(c.tester, '技术 · 高级工程师');
      final call = c.api.lastCall('PUT', '/api/users/{id}');
      expect(call, isNotNull, reason: '没发出改职称的请求');
      expect(call!['jobTitle'], '高级工程师');
      expect(call.toString(), 'PUT /api/users/3');
      expect(textOnTop('李四的职称已改为高级工程师'), findsOneWidget);
    }),
    Coverage('变更~2', '李四那一行：弹表单，职位名可改', (c) async {
      expect(textOnTop('变更人员：李四'), findsOneWidget);
    }),
    Coverage('未设置', '赵六那一行：已经是「未设置」，再选一次是同一个值，'
        '`JobTitleSelect` 有意不重复触发，故不发请求、界面不变', (c) async {
      await _pickFromMenu(c.tester, '未设置');
      // 规格只写了「以下拉框逐人修改职称」，没规定重复选中同一项要怎样 ——
      // 这里如实记下实现的选择：值没变就不发请求（见 JobTitleSelect 里
      // `next != value` 那半个条件），免得白跑一趟还谎报「已改」。
      expect(c.api.called('PUT', '/api/users/{id}'), isFalse,
          reason: '值没变却发了请求');
      expect(textOnTop('未设置'), findsOneWidget, reason: '那一行不是「未设置」了');
    }),
    Coverage('变更~3', '赵六那一行：弹表单', (c) async {
      expect(textOnTop('变更人员：赵六'), findsOneWidget);
    }),
    Coverage('离职', '先二次确认，不直接发请求（确认框本身是另一个界面）', (c) async {
      expect(textOnTop('办理离职'), findsOneWidget);
      expect(c.api.called('DELETE', '/api/users/{id}'), isFalse,
          reason: '还没确认就把人离职了');
    }),
    Coverage('复职', '赵六已离职，点一下直接复职并报结果', (c) async {
      expect(c.api.called('POST', '/api/users/{id}/enable'), isTrue);
      expect(textOnTop('已复职：赵六'), findsOneWidget);
    }),
  ]);

  final create = _page(
    '录入人员弹窗',
    () => const AdminUsersPage(),
    // 表单先填成「填全了」的样子：保存那条登记项要断言的是真发请求那条路，
    // 不是「空表单被拦下」。
    after: (tester) async {
      await _tapId(tester, '录入人员');
      await _type(tester, '登录名', 'xiaoming');
      await _type(tester, '口令', 'pw123456');
      await _type(tester, '姓名', '小明');
    },
  );
  coverScreen(create, <Coverage>[
    Coverage('员工', '职位名默认取集合里最低那一档；选「管理员」后框里随之变',
        (c) async {
      await _pickFromMenu(c.tester, '管理员');
      expect(textOnTop('管理员'), findsOneWidget);
    }),
    Coverage('未设置', '职称默认未设置；选「技术 · 高级工程师」后框里随之变',
        (c) async {
      await _pickFromMenu(c.tester, '技术 · 高级工程师');
      expect(textOnTop('技术 · 高级工程师'), findsOneWidget);
    }),
    Coverage('研发部', '归属是多对多，勾上这一个部门', (c) async {
      _expectChip(c.tester, '研发部', selected: true);
    }),
    Coverage('平台组', '同上，团队也勾一个', (c) async {
      _expectChip(c.tester, '平台组', selected: true);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      _expectNoDialog(c.tester);
      expect(c.api.called('POST', '/api/users'), isFalse);
    }),
    Coverage('保存', '把表单里的东西送 POST /api/users，关闭弹窗并报「已录入人员」',
        (c) async {
      final call = c.api.lastCall('POST', '/api/users');
      expect(call, isNotNull, reason: '没发出录入请求');
      expect(call!['username'], 'xiaoming');
      expect(call['name'], '小明');
      expect(call['position'], '员工');
      expect(call['departmentIds'], <int>[]);
      expect(call['teamIds'], <int>[]);
      expect(textOnTop('已录入人员'), findsOneWidget);
      _expectNoDialog(c.tester);
    }),
  ]);

  final edit = _page(
    '变更人员弹窗',
    () => const AdminUsersPage(),
    after: (tester) => _tapId(tester, '变更~2'),
  );
  coverScreen(edit, <Coverage>[
    Coverage('研发工程师', '改李四的职位名，选「管理员」后框里随之变', (c) async {
      await _pickFromMenu(c.tester, '管理员');
      expect(textOnTop('管理员'), findsOneWidget);
    }),
    Coverage('研发部', '李四本来就在研发部，点一下取消这个归属', (c) async {
      _expectChip(c.tester, '研发部', selected: false);
    }),
    Coverage('平台组', '同上，团队归属也取消', (c) async {
      _expectChip(c.tester, '平台组', selected: false);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('变更人员：李四'), findsNothing);
      expect(c.api.called('PUT', '/api/users/{id}'), isFalse);
    }),
    Coverage('保存', '把改动送 PUT /api/users/3，关闭弹窗并报「已保存变更」', (c) async {
      final call = c.api.lastCall('PUT', '/api/users/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'PUT /api/users/3');
      expect(call!['name'], '李四');
      expect(textOnTop('已保存变更'), findsOneWidget);
      expect(textOnTop('变更人员：李四'), findsNothing, reason: '弹窗没关');
    }),
  ]);

  final confirm = _page(
    '离职确认弹窗',
    () => const AdminUsersPage(),
    after: (tester) => _tapId(tester, '离职'),
  );
  coverScreen(confirm, <Coverage>[
    Coverage('取消', '什么都不做，人还在职', (c) async {
      expect(textOnTop('办理离职'), findsNothing);
      expect(c.api.called('DELETE', '/api/users/{id}'), isFalse);
    }),
    Coverage('确认离职', 'DELETE /api/users/3，报「已办理离职：李四」', (c) async {
      final call = c.api.lastCall('DELETE', '/api/users/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'DELETE /api/users/3');
      expect(textOnTop('已办理离职：李四'), findsOneWidget);
    }),
  ]);

  final fail = Screen(
    id: '人员管理页 · 取数失败',
    api: () {
      var attempts = 0;
      return FakeApi(fallback: adminHandler())
        ..on('GET', '/api/users', (call) {
          attempts++;
          return attempts == 1
              ? failJson(500, '取名单时服务端出错')
              : okJson(usersJson());
        });
    },
    open: (tester, session) async {
      await signInAsAdmin(session);
      await pumpPage(tester, session, const Scaffold(body: AdminUsersPage()),
          size: _viewport, devicePixelRatio: 1);
    },
  );
  coverScreen(fail, <Coverage>[
    Coverage('重试', '重新取一次名单，取到了就换成表格', (c) async {
      expect(textOnTop('取名单时服务端出错'), findsNothing);
      _expectCount('共 3 人，当前显示 3 人');
      expect(c.api.count('GET', '/api/users'), 2);
    }),
    Coverage('刷新', '同样重新取一次', (c) async {
      _expectCount('共 3 人，当前显示 3 人');
      expect(c.api.count('GET', '/api/users'), 2);
    }),
    // 取数失败时工具栏照样在，这几个控件与正常态是同一份实现，故各点一次
    // 确认它们在失败态下也还能用。
    Coverage('全部', '职位名筛选：候选值来自 meta 接口，失败态下没取到，'
        '点开只有「全部」这一项', (c) async {
      // 菜单一弹出来就是一条单独的路由，下层页面上的字被 `onTopRoute` 挡掉了。
      expect(textOnTop('全部'), findsOneWidget);
    }),
    Coverage('含离职', '失败态下这个开关照样能切', (c) async {
      _expectChip(c.tester, '含离职', selected: true);
    }),
    Coverage('录入人员', '失败态下也弹得出表单', (c) async {
      expect(textOnTop('录入人员'), findsOneWidget);
    }),
  ]);
}

// ── 组织架构 ─────────────────────────────────────────────────────

void _orgScreens() {
  final departments = _page('组织架构页 · 部门页签', () => const AdminOrgPage());
  coverScreen(departments, <Coverage>[
    Coverage('刷新', '树与两张平表一起重取（刷新按钮发四路请求）', (c) async {
      expect(c.api.count('GET', '/api/org/tree'), 2);
    }),
    Coverage('创立部门', '弹出「创立部门」表单', (c) async {
      expect(textOnTop('创立部门'), findsOneWidget);
      expect(textOnTop('部门名称'), findsOneWidget);
    }),
    Coverage('公司', '树上的根节点，点一下收起它下面整棵子树', (c) async {
      expect(textOnTop('李四'), findsNothing);
      expect(textOnTop('公司'), findsOneWidget);
      // 「研发部」在树上一条、右边部门列表里一条；收起后只剩列表那条。
      expect(textOnTop('研发部'), findsNWidgets(1));
    }),
    Coverage('研发部', '收起研发部这一层，平台组与它的人都随之收走', (c) async {
      expect(textOnTop('李四'), findsNothing);
      expect(textOnTop('研发部'), findsWidgets);
      // 团队列表在另一个页签上，此刻不在树里，故「平台组」整个消失。
      expect(textOnTop('平台组'), findsNothing);
    }),
    Coverage('平台组', '收起最里面一层，挂在它下面的人消失', (c) async {
      expect(textOnTop('李四'), findsNothing);
    }),
    Coverage('部门', '已经是当前页签，界面不变', (c) async {
      expect(textOnTop('负责人：王五'), findsWidgets);
    }),
    Coverage('团队', '切到团队页签', (c) async {
      expect(textOnTop('创建团队'), findsOneWidget);
    }),
    Coverage('变更', '弹出「变更部门」表单，名称与负责人已带好', (c) async {
      expect(textOnTop('变更部门'), findsOneWidget);
      expect(_fieldText(c.tester, '部门名称'), '研发部');
      expect(textOnTop('王五（管理员）'), findsOneWidget);
    }),
    Coverage('成员', '弹出挑人弹层（部门成员是多对多）', (c) async {
      expect(textOnTop('研发部 · 成员'), findsOneWidget);
    }),
    Coverage('删除', '先二次确认，不直接发请求', (c) async {
      expect(textOnTop('删除部门'), findsOneWidget);
      expect(c.api.called('DELETE', '/api/org/departments/{id}'), isFalse);
    }),
  ]);

  final teams = _page(
    '组织架构页 · 团队页签',
    () => const AdminOrgPage(),
    after: (tester) => _tapId(tester, '团队'),
  );
  coverScreen(teams, <Coverage>[
    Coverage('刷新', '树与两张平表一起重取', (c) async {
      expect(c.api.count('GET', '/api/org/tree'), 2);
    }),
    Coverage('创立部门', '弹「创立部门」表单（这个动作与页签无关）', (c) async {
      expect(textOnTop('部门名称'), findsOneWidget);
    }),
    Coverage('公司', '收起整棵子树', (c) async {
      // 部门列表在另一个页签上，此刻不在树里，故「研发部」跟着树一起消失。
      expect(textOnTop('研发部'), findsNothing);
      expect(textOnTop('李四'), findsNothing);
    }),
    Coverage('研发部', '收起这一层', (c) async {
      expect(textOnTop('李四'), findsNothing);
      expect(textOnTop('平台组'), findsNWidgets(1));
    }),
    Coverage('平台组', '收起最里面一层', (c) async {
      expect(textOnTop('李四'), findsNothing);
    }),
    Coverage('部门', '切回部门页签', (c) async {
      expect(textOnTop('还没有部门。创立部门是这条链的第一环。'), findsNothing);
      expect(textOnTop('负责人：王五'), findsWidgets);
    }),
    Coverage('团队', '已经是当前页签，界面不变', (c) async {
      expect(textOnTop('团队由部门负责人在本部门内创建，创建时就得点名负责人。'),
          findsOneWidget);
    }),
    Coverage('创建团队', '弹出「创建团队」表单，负责人必填', (c) async {
      expect(textOnTop('创建团队'), findsOneWidget);
      expect(textOnTop('请任命一位负责人'), findsNothing);
    }),
    Coverage('变更', '弹出「变更团队」表单', (c) async {
      expect(textOnTop('变更团队'), findsOneWidget);
    }),
    Coverage('成员', '弹出挑人弹层', (c) async {
      expect(textOnTop('平台组 · 成员'), findsOneWidget);
    }),
    Coverage('删除', '先二次确认，不直接发请求', (c) async {
      expect(textOnTop('删除团队'), findsOneWidget);
      expect(c.api.called('DELETE', '/api/org/teams/{id}'), isFalse);
    }),
  ]);

  final createDept = _page(
    '创立部门弹窗',
    () => const AdminOrgPage(),
    // 部门必须点名负责人才能建（「逐级建立」从任命开始），故先把名称与负责人
    // 都填上，保存那条登记项验的是真发请求那条路。
    after: (tester) async {
      await _tapId(tester, '创立部门');
      await _type(tester, '部门名称', '平台部');
      await _tapId(tester, '未选择');
      await _pickFromMenu(tester, '王五（管理员）');
    },
  );
  coverScreen(createDept, <Coverage>[
    Coverage('王五（管理员）', '负责人下拉：选「李四（研发工程师）」后框里随之变',
        (c) async {
      await _pickFromMenu(c.tester, '李四（研发工程师）');
      expect(textOnTop('李四（研发工程师）'), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('部门名称'), findsNothing);
      expect(c.api.called('POST', '/api/org/departments'), isFalse);
    }),
    Coverage('保存', '把名称与负责人送 POST /api/org/departments，关闭弹窗并报「已创立部门」',
        (c) async {
      final call = c.api.lastCall('POST', '/api/org/departments');
      expect(call, isNotNull, reason: '没发出创立请求');
      expect(call!['name'], '平台部');
      expect(call['leaderId'], 1);
      expect(textOnTop('已创立部门'), findsOneWidget);
      expect(textOnTop('部门名称'), findsNothing, reason: '弹窗没关');
    }),
  ]);

  final editDept = _page(
    '变更部门弹窗',
    () => const AdminOrgPage(),
    after: (tester) => _tapId(tester, '变更'),
  );
  coverScreen(editDept, <Coverage>[
    Coverage('王五（管理员）', '负责人下拉：候选里有李四，选他之后框里随之变', (c) async {
      await _pickFromMenu(c.tester, '李四（研发工程师）');
      expect(textOnTop('李四（研发工程师）'), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('变更部门'), findsNothing);
      expect(c.api.called('PUT', '/api/org/departments/{id}'), isFalse);
    }),
    Coverage('保存', '把名称与负责人送 PUT /api/org/departments/10，报「已保存部门」',
        (c) async {
      final call = c.api.lastCall('PUT', '/api/org/departments/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'PUT /api/org/departments/10');
      expect(call!['name'], '研发部');
      expect(call['leaderId'], 1);
      expect(textOnTop('已保存部门'), findsOneWidget);
    }),
  ]);

  final deptMembers = _page(
    '部门成员挑选弹层',
    () => const AdminOrgPage(),
    // 先开弹层，再去掉一个人：这样一来「确定」那条登记项点下去时**确实有改动**，
    // 验的才是真发请求那条路（没改动时实现会原地返回，一个请求都不发）。
    after: (tester) async {
      await _tapId(tester, '成员');
      await _tapId(tester, '王五');
    },
  );
  coverScreen(deptMembers, <Coverage>[
    Coverage('李四', '他本来就在研发部里，点一下把他去掉（已选 1 人 → 0 人）', (c) async {
      expect(_pickerTile(c.tester, '李四').value, isFalse);
      expect(textOnTop('已选 0 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('王五', '开场就被去掉的人：点一下又加回来（已选 1 人 → 2 人）', (c) async {
      expect(_pickerTile(c.tester, '王五').value, isTrue);
      expect(textOnTop('已选 2 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('赵六', '候选里的其他人：点一下勾上他（已选 1 人 → 2 人）', (c) async {
      expect(_pickerTile(c.tester, '赵六').value, isTrue);
      expect(textOnTop('已选 2 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('取消', '改动摆在那儿也不作数：一个成员都不动', (c) async {
      expect(textOnTop('研发部 · 成员'), findsNothing);
      expect(c.api.called('POST', '/api/org/departments/{id}/members'), isFalse);
      expect(c.api.called('DELETE', '/api/org/departments/{id}/members/{userId}'),
          isFalse);
    }),
    Coverage('确定', '把改动落实：王五被去掉 → DELETE /api/org/departments/10/members/1，'
        '报「已更新 研发部 的成员」', (c) async {
      final call = c.api
          .lastCall('DELETE', '/api/org/departments/{id}/members/{userId}');
      expect(call, isNotNull, reason: '没发出移除成员的请求');
      expect(call.toString(), 'DELETE /api/org/departments/10/members/1');
      expect(textOnTop('已更新 研发部 的成员'), findsOneWidget);
    }),
  ]);

  final deptDelete = _page(
    '删除部门确认弹窗',
    () => const AdminOrgPage(),
    after: (tester) => _tapId(tester, '删除'),
  );
  coverScreen(deptDelete, <Coverage>[
    Coverage('取消', '什么都不做，部门还在', (c) async {
      expect(textOnTop('删除部门'), findsNothing);
      expect(c.api.called('DELETE', '/api/org/departments/{id}'), isFalse);
    }),
    Coverage('确认删除', 'DELETE /api/org/departments/10，报「已删除部门：研发部」',
        (c) async {
      final call = c.api.lastCall('DELETE', '/api/org/departments/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'DELETE /api/org/departments/10');
      expect(textOnTop('已删除部门：研发部'), findsOneWidget);
    }),
  ]);

  final createTeam = _page(
    '创建团队弹窗',
    () => const AdminOrgPage(),
    after: (tester) async {
      await _tapId(tester, '团队');
      await _tapId(tester, '创建团队');
      await _type(tester, '团队名称', '基础架构组');
      await _tapId(tester, '未选择');
      await _pickFromMenu(tester, '王五（管理员）');
    },
  );
  coverScreen(createTeam, <Coverage>[
    Coverage('王五（管理员）', '负责人下拉：候选来自「本部门内的人」，选李四后框里随之变',
        (c) async {
      await _pickFromMenu(c.tester, '李四（研发工程师）');
      expect(textOnTop('李四（研发工程师）'), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('团队名称'), findsNothing);
      expect(c.api.called('POST', '/api/org/teams'), isFalse);
    }),
    Coverage('保存', '把名称与负责人送 POST /api/org/teams，报「已创建团队」', (c) async {
      final call = c.api.lastCall('POST', '/api/org/teams');
      expect(call, isNotNull, reason: '没发出创建请求');
      expect(call!['name'], '基础架构组');
      expect(call['leaderId'], 1);
      expect(textOnTop('已创建团队'), findsOneWidget);
      expect(textOnTop('团队名称'), findsNothing, reason: '弹窗没关');
    }),
  ]);

  final editTeam = _page(
    '变更团队弹窗',
    () => const AdminOrgPage(),
    after: (tester) async {
      await _tapId(tester, '团队');
      await _tapId(tester, '变更');
    },
  );
  coverScreen(editTeam, <Coverage>[
    Coverage('王五（管理员）', '负责人下拉：选李四后框里随之变', (c) async {
      await _pickFromMenu(c.tester, '李四（研发工程师）');
      expect(textOnTop('李四（研发工程师）'), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('变更团队'), findsNothing);
      expect(c.api.called('PUT', '/api/org/teams/{id}'), isFalse);
    }),
    Coverage('保存', '送 PUT /api/org/teams/20，报「已保存团队」', (c) async {
      final call = c.api.lastCall('PUT', '/api/org/teams/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'PUT /api/org/teams/20');
      expect(call!['name'], '平台组');
      expect(textOnTop('已保存团队'), findsOneWidget);
    }),
  ]);

  final teamMembers = _page(
    '团队成员挑选弹层',
    () => const AdminOrgPage(),
    // 同上面那个弹层：先勾一个新人，让「确定」点下去时手上有改动可落实 ——
    // 这一路验的是「加人」的 POST（上面那个弹层验的是「去人」的 DELETE）。
    after: (tester) async {
      await _tapId(tester, '团队');
      await _tapId(tester, '成员');
      await _tapId(tester, '李四');
    },
  );
  coverScreen(teamMembers, <Coverage>[
    Coverage('李四', '开场就勾上的新人：点一下去掉他（已选 2 人 → 1 人）', (c) async {
      expect(_pickerTile(c.tester, '李四').value, isFalse);
      expect(textOnTop('已选 1 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('王五', '他已经在平台组里，点一下去掉（已选 2 人 → 1 人）', (c) async {
      expect(_pickerTile(c.tester, '王五').value, isFalse);
      expect(textOnTop('已选 1 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('赵六', '同上（已选 2 人 → 3 人）', (c) async {
      expect(_pickerTile(c.tester, '赵六').value, isTrue);
      expect(textOnTop('已选 3 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('取消', '改动摆在那儿也不作数', (c) async {
      expect(textOnTop('平台组 · 成员'), findsNothing);
      expect(c.api.called('POST', '/api/org/teams/{id}/members'), isFalse);
      expect(c.api.called('DELETE', '/api/org/teams/{id}/members/{userId}'),
          isFalse);
    }),
    Coverage('确定', '把改动落实：李四加进平台组 → POST /api/org/teams/20/members，'
        '报「已更新 平台组 的成员」', (c) async {
      final call = c.api.lastCall('POST', '/api/org/teams/{id}/members');
      expect(call, isNotNull, reason: '没发出加入成员的请求');
      expect(call.toString(), 'POST /api/org/teams/20/members');
      expect(call!['userId'], 3);
      expect(textOnTop('已更新 平台组 的成员'), findsOneWidget);
    }),
  ]);

  final teamDelete = _page(
    '删除团队确认弹窗',
    () => const AdminOrgPage(),
    after: (tester) async {
      await _tapId(tester, '团队');
      await _tapId(tester, '删除');
    },
  );
  coverScreen(teamDelete, <Coverage>[
    Coverage('取消', '什么都不做，团队还在', (c) async {
      expect(textOnTop('删除团队'), findsNothing);
      expect(c.api.called('DELETE', '/api/org/teams/{id}'), isFalse);
    }),
    Coverage('确认删除', 'DELETE /api/org/teams/20，报「已删除团队：平台组」', (c) async {
      final call = c.api.lastCall('DELETE', '/api/org/teams/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'DELETE /api/org/teams/20');
      expect(textOnTop('已删除团队：平台组'), findsOneWidget);
    }),
  ]);

  final fail = Screen(
    id: '组织架构页 · 取数失败',
    api: () {
      var attempts = 0;
      return FakeApi(fallback: adminHandler())
        ..on('GET', '/api/org/tree', (call) {
          attempts++;
          return attempts == 1
              ? failJson(500, '取组织树时服务端出错')
              : okJson(orgTreeJson());
        });
    },
    open: (tester, session) async {
      await signInAsAdmin(session);
      await pumpPage(tester, session, const Scaffold(body: AdminOrgPage()),
          size: _viewport, devicePixelRatio: 1);
    },
  );
  coverScreen(fail, <Coverage>[
    Coverage('重试', '重新取一次树，取到了就把树画出来', (c) async {
      expect(textOnTop('取组织树时服务端出错'), findsNothing);
      expect(textOnTop('公司'), findsOneWidget);
      expect(c.api.count('GET', '/api/org/tree'), 2);
    }),
    Coverage('刷新', '同样重新取一次', (c) async {
      expect(textOnTop('公司'), findsOneWidget);
      expect(c.api.count('GET', '/api/org/tree'), 2);
    }),
    Coverage('创立部门', '失败态下也弹得出表单', (c) async {
      expect(textOnTop('部门名称'), findsOneWidget);
    }),
  ]);
}

// ── 任务管理 ─────────────────────────────────────────────────────

void _taskScreens() {
  final page = _page('任务管理页',
    size: _taskViewport, () => const AdminTasksPage());
  coverScreen(page, <Coverage>[
    Coverage('刷新', '重新取一次任务与三个取值集合', (c) async {
      expect(c.api.count('GET', '/api/tasks'), 2);
    }),
    Coverage('新建任务', '弹出「新建任务」表单', (c) async {
      expect(textOnTop('新建任务'), findsOneWidget);
      expect(textOnTop('任务名'), findsOneWidget);
    }),
    Coverage('全部~1', '状态筛选（三个下拉在树里的先后是 状态、紧急程度、来源）：选「已关闭」剩两条',
        (c) async {
      await _pickFromMenu(c.tester, '已关闭');
      _expectCount('共 4 条，当前显示 2 条');
    }),
    Coverage('全部~2', '紧急程度筛选：选「高」剩两条', (c) async {
      await _pickFromMenu(c.tester, '高');
      _expectCount('共 4 条，当前显示 2 条');
    }),
    Coverage('全部~3', '来源筛选：选「公司」剩下公司派发的两条', (c) async {
      await _pickFromMenu(c.tester, '公司');
      _expectCount('共 4 条，当前显示 2 条');
    }),
    Coverage('详情~1', '弹出这条任务的详情（原文与日志条都在这里）', (c) async {
      expect(textOnTop('容器镜像归属改造'), findsWidgets);
      expect(textOnTop('日志条（进度即它的条数）'), findsOneWidget);
      expect(textOnTop('改完了 image_id 的解析'), findsOneWidget);
    }),
    Coverage('变更~1', '弹出「变更任务」表单，原值已带好', (c) async {
      expect(textOnTop('变更任务'), findsOneWidget);
    }),
    Coverage('标记完成~1', 'POST /api/tasks/1/finish，报「已标记完成：容器镜像归属改造」',
        (c) async {
      final call = c.api.lastCall('POST', '/api/tasks/{id}/finish');
      expect(call, isNotNull, reason: '没发出标记完成的请求');
      expect(call.toString(), 'POST /api/tasks/1/finish');
      expect(textOnTop('已标记完成：容器镜像归属改造'), findsOneWidget);
    }),
    Coverage('删除~1', '先二次确认，不直接发请求', (c) async {
      expect(textOnTop('删除任务'), findsOneWidget);
      expect(c.api.called('DELETE', '/api/tasks/{id}'), isFalse);
    }),
    Coverage('详情~2', '弹出第二条的详情', (c) async {
      expect(textOnTop('把月报导成表格'), findsOneWidget);
    }),
    Coverage('变更~2', '弹出第二条的变更表单', (c) async {
      expect(textOnTop('变更任务'), findsOneWidget);
    }),
    Coverage('标记完成~2', 'POST /api/tasks/2/finish', (c) async {
      final call = c.api.lastCall('POST', '/api/tasks/{id}/finish');
      expect(call, isNotNull);
      expect(call.toString(), 'POST /api/tasks/2/finish');
      expect(textOnTop('已标记完成：导出功能'), findsOneWidget);
    }),
    Coverage('删除~2', '先二次确认', (c) async {
      expect(textOnTop('删除任务'), findsOneWidget);
    }),
    // 第三条的创建者不是当前登录人（creatorId = 9），故它那一行没有
    // 「标记完成 / 重新打开」——规格点名了这一处执行者。这里顺带把它验了：
    // 登记表里没有第三条的完成按钮，而枚举也不该有它（对不齐就会红）。
    Coverage('详情~3', '弹出第三条的详情', (c) async {
      expect(textOnTop('日报汇总'), findsWidgets);
    }),
    Coverage('变更~3', '弹出第三条的变更表单', (c) async {
      expect(textOnTop('变更任务'), findsOneWidget);
    }),
    Coverage('删除~3', '先二次确认', (c) async {
      expect(textOnTop('删除任务'), findsOneWidget);
    }),
    Coverage('详情~4', '弹出第四条的详情', (c) async {
      expect(textOnTop('快照回落收口'), findsWidgets);
    }),
    Coverage('变更~4', '弹出第四条的变更表单', (c) async {
      expect(textOnTop('变更任务'), findsOneWidget);
    }),
    Coverage('重新打开', '第四条已关闭且是本人建的：POST /api/tasks/4/reopen',
        (c) async {
      final call = c.api.lastCall('POST', '/api/tasks/{id}/reopen');
      expect(call, isNotNull, reason: '没发出重新打开的请求');
      expect(call.toString(), 'POST /api/tasks/4/reopen');
      expect(textOnTop('已重新打开：快照回落收口'), findsOneWidget);
    }),
    Coverage('删除~4', '先二次确认', (c) async {
      expect(textOnTop('删除任务'), findsOneWidget);
    }),
  ]);

  final detail = _page(
    '任务详情弹窗',
    size: _taskViewport,
    () => const AdminTasksPage(),
    after: (tester) => _tapId(tester, '详情~1'),
  );
  coverScreen(detail, <Coverage>[
    Coverage('关闭', '关掉详情，回到列表', (c) async {
      expect(textOnTop('日志条（进度即它的条数）'), findsNothing);
      expect(textOnTop('共 4 条，当前显示 4 条'), findsOneWidget);
    }),
  ]);

  final create = _page(
    '新建任务弹窗',
    size: _taskViewport,
    () => const AdminTasksPage(),
    after: (tester) async {
      await _tapId(tester, '新建任务');
      await _type(tester, '任务名', '归档旧任务');
    },
  );
  coverScreen(create, <Coverage>[
    Coverage('低', '紧急程度默认取集合里最后一档；选「高」后框里随之变', (c) async {
      await _pickFromMenu(c.tester, '高');
      expect(textOnTop('高'), findsOneWidget);
    }),
    Coverage('指定关联人', '打开多对多挑人弹层', (c) async {
      expect(textOnTop('关联人（多对多）'), findsOneWidget);
    }),
    Coverage('开始时间·icon:event', '走系统日期/时刻选择器（选择器本身是系统界面，这里只验它被叫起来了）',
        (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('截止时间·icon:event', '同上', (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('任务名'), findsNothing);
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
    Coverage('保存', '把表单送 POST /api/tasks，关闭弹窗并报「已创建任务」', (c) async {
      final call = c.api.lastCall('POST', '/api/tasks');
      expect(call, isNotNull, reason: '没发出创建请求');
      expect(call!['name'], '归档旧任务');
      expect(call['priority'], '低');
      expect(textOnTop('已创建任务'), findsOneWidget);
      expect(textOnTop('任务名'), findsNothing, reason: '弹窗没关');
    }),
  ]);

  final edit = _page(
    '变更任务弹窗',
    size: _taskViewport,
    () => const AdminTasksPage(),
    after: (tester) => _tapId(tester, '变更~1'),
  );
  coverScreen(edit, <Coverage>[
    Coverage('高', '原值是「高」，选「低」后框里随之变', (c) async {
      await _pickFromMenu(c.tester, '低');
      expect(textOnTop('低'), findsOneWidget);
    }),
    Coverage('关联人 1 人', '原关联人带上来了，点开可以重挑', (c) async {
      expect(textOnTop('关联人（多对多）'), findsOneWidget);
    }),
    Coverage('开始时间·icon:close', '清掉开始时间：那一格回到「未设置」，清除图标随之消失',
        (c) async {
      expect(textOnTop('未设置'), findsOneWidget);
    }),
    Coverage('开始时间·icon:event', '走系统日期/时刻选择器', (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('截止时间·icon:close', '清掉截止时间', (c) async {
      expect(textOnTop('未设置'), findsWidgets);
    }),
    Coverage('截止时间·icon:event', '走系统日期/时刻选择器', (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('取消', '什么都不做，也不发请求', (c) async {
      expect(textOnTop('变更任务'), findsNothing);
      expect(c.api.called('PUT', '/api/tasks/{id}'), isFalse);
    }),
    Coverage('保存', '把表单送 PUT /api/tasks/1，报「已保存变更」', (c) async {
      final call = c.api.lastCall('PUT', '/api/tasks/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'PUT /api/tasks/1');
      expect(call!['name'], '容器镜像归属改造');
      expect(textOnTop('已保存变更'), findsOneWidget);
    }),
  ]);

  final assignees = _page(
    '选中关联人弹层',
    size: _taskViewport,
    () => const AdminTasksPage(),
    // 先勾一个：这样「确定」点下去时手上有改动，「选中的带回表单」才有东西可验。
    after: (tester) async {
      await _tapId(tester, '新建任务');
      await _tapId(tester, '指定关联人');
      await _tapId(tester, '王五');
    },
  );
  coverScreen(assignees, <Coverage>[
    Coverage('王五', '开场就勾上的人：点一下取消他（1 人 → 0 人）', (c) async {
      expect(_pickerTile(c.tester, '王五').value, isFalse);
      expect(textOnTop('已选 0 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('李四', '候选里勾上他（1 人 → 2 人）', (c) async {
      expect(_pickerTile(c.tester, '李四').value, isTrue);
      expect(textOnTop('已选 2 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('赵六', '同上（1 人 → 2 人）', (c) async {
      expect(_pickerTile(c.tester, '赵六').value, isTrue);
      expect(textOnTop('已选 2 人 / 共 3 人'), findsOneWidget);
    }),
    Coverage('取消', '取消与「一个都不选」是两回事，这里不动表单', (c) async {
      expect(textOnTop('关联人（多对多）'), findsNothing);
      // 表单上那颗按钮保持初样：勾的人没带回去。
      expect(textOnTop('指定关联人'), findsOneWidget);
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
    Coverage('确定', '选中的带回表单，按钮上的数字跟着变', (c) async {
      expect(textOnTop('关联人（多对多）'), findsNothing);
      expect(textOnTop('关联人 1 人'), findsOneWidget);
    }),
  ]);

  final delete = _page(
    '删除任务确认弹窗',
    size: _taskViewport,
    () => const AdminTasksPage(),
    after: (tester) => _tapId(tester, '删除~1'),
  );
  coverScreen(delete, <Coverage>[
    Coverage('取消', '什么都不做，任务还在', (c) async {
      expect(textOnTop('删除任务'), findsNothing);
      expect(c.api.called('DELETE', '/api/tasks/{id}'), isFalse);
    }),
    Coverage('确认删除', 'DELETE /api/tasks/1，报「已删除任务：容器镜像归属改造」', (c) async {
      final call = c.api.lastCall('DELETE', '/api/tasks/{id}');
      expect(call, isNotNull);
      expect(call.toString(), 'DELETE /api/tasks/1');
      expect(textOnTop('已删除任务：容器镜像归属改造'), findsOneWidget);
    }),
  ]);

  final fail = Screen(
    id: '任务管理页 · 取数失败',
    api: () {
      var attempts = 0;
      return FakeApi(fallback: adminHandler())
        ..on('GET', '/api/tasks', (call) {
          attempts++;
          return attempts == 1
              ? failJson(500, '取任务时服务端出错')
              : okJson(tasksJson());
        });
    },
    open: (tester, session) async {
      await signInAsAdmin(session);
      await pumpPage(tester, session, const Scaffold(body: AdminTasksPage()),
          size: _viewport, devicePixelRatio: 1);
    },
  );
  coverScreen(fail, <Coverage>[
    Coverage('重试', '重新取一次任务，取到了就换成列表', (c) async {
      expect(textOnTop('取任务时服务端出错'), findsNothing);
      _expectCount('共 4 条，当前显示 4 条');
      expect(c.api.count('GET', '/api/tasks'), 2);
    }),
    Coverage('刷新', '同样重新取一次', (c) async {
      _expectCount('共 4 条，当前显示 4 条');
      expect(c.api.count('GET', '/api/tasks'), 2);
    }),
    Coverage('新建任务', '失败态下也弹得出表单', (c) async {
      expect(textOnTop('任务名'), findsOneWidget);
    }),
    Coverage('全部~1', '状态筛选：候选值来自 meta 接口，失败态下没取到，'
        '点开只有「全部」这一项', (c) async {
      // 菜单一弹出来就是一条单独的路由，下层页面上的字被 `onTopRoute` 挡掉了，
      // 所以这里看得见的只有菜单自己的内容。
      expect(textOnTop('全部'), findsOneWidget);
    }),
    Coverage('全部~2', '紧急程度筛选：同上，只有「全部」一项', (c) async {
      expect(textOnTop('全部'), findsOneWidget);
    }),
    Coverage('全部~3', '来源筛选：这一只的取值写死在客户端（个人/公司），'
        '失败态下也照样能选', (c) async {
      await _pickFromMenu(c.tester, '个人');
      expect(textOnTop('共 0 条，当前显示 0 条'), findsOneWidget,
          reason: '选完来源之后行数提示没回来');
      expect(textOnTop('个人'), findsOneWidget);
    }),
  ]);
}
