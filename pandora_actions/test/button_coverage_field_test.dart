/// 员工端**每一个可点的东西**都点一遍，并核对着登记表里写的那件事是否真的
/// 发生了。机制与口径见 test/support/tappables.dart 的文件头 —— 本文件只放
/// 「有哪些界面、每个界面上有哪些控件、点了之后应当发生什么」。
///
/// ## 一个界面 = 一个 [Screen]
///
/// 不只是「一个页面」：同一个页面在不同状态下摆出的控件不同（取数失败时多一个
/// 「重试」、这一天没写日志时「编辑」换成「写日志」），同一条链路走到的那一层
/// 页面（某日的日视图、任务详情、历史日志、编辑器、引用任务弹层）也是独立的
/// 一层 —— 它们盖住下层，下层那些控件此刻点不到。所以界面的切法是「此刻能
/// 点到的那一组控件」。
///
/// 唯二的例外，都是「不进这一层就点不到那颗按钮」：
///
/// - **员工端外壳 + 主页**由真入口 `FieldApp` 挂起来：底部导航不属于任何一页，
///   只有在外壳里才点得到。外壳那条路要先把五个入口走一遍 —— 理由见
///   [_openFieldApp]，不是可选的步骤。
/// - **「任务取数失败」那一屏上的翻转**：任务面与日志面同在一个 `IndexedStack`
///   里保活，翻过去之后任务面才可见、那一面上的「重试」才点得到，故那一条
///   单独写。
///
/// 反过来，**同一页的其它三个板块页只登记一次**（`板块内容页`）：四格点进去
/// 是同一个页面、同一种行，差别只在筛出来的任务。四格的筛选口径在点板块标题
/// 那四条里各自断言过了。
///
/// ## 嵌在整行可点区里的按钮
///
/// 「打开任务详情」（任务行展开后可见）、「重试」（主页任务行的日志条取不到时
/// 可见）都嵌在那一行自己的 `InkWell` 里。枚举规则认定「有可点祖先的子控件
/// 是那一行的内部实现」，故它们不会单独出现在控件清单里。这种按钮由**所在行
/// 那一条**顺手点掉并断言（见 [_journalBody]、[_homeBody]），并在预期里写明
/// 为什么跑到这里点 —— 不能因为枚举不到就放过。
///
/// 为了不靠人记：每个 [Screen] 都带一张**嵌套控件点名册**（`nested`），写明
/// 这个界面上藏了哪些、各由哪一条登记点掉（[Screen.nested]）。点按过程中凡是
/// 冒出一个不在册子里的嵌套控件，用例就失败 —— 与登记表比对是同一个口径，
/// 只是这一路枚举不到、要单独数。此刻整份册子只有
/// [_journalRowNested] 一条：任务行里那个「打开任务详情」。
///
/// ## 打开时还看不见的按钮
///
/// 枚举只做一遍，做在界面**安顿下来那一刻**。故「点一下才冒出来」的按钮与嵌
/// 套按钮是同一个隐患：它不在那一刻的清单里，登记表比对与点名册都管不到它。
/// 视图页那颗「回到本月」就是这样一颗 —— 它只在不在当月时才摆出来。
///
/// 这一类的堵法与嵌套按钮不同：**把界面开到它出现的那一态去**（[Screen.open]
/// 里先翻一次月，见 `视图 · 翻过月`）。之后它跟别的控件一样在清单里、一样要
/// 登记、一样被点到。所以本文件里凡是「某控件只在某态下才有」的，都单独摆一
/// 屏：翻过月的视图、不在今天的日志页、取数失败的那几屏。
///
/// ## 视口
///
/// 员工端是手机竖屏界面，宽度取 360 逻辑像素（1080 / dpr 3）。**高度要给足**：
/// 一屏放不下时视口外的控件枚举不到，会悄悄漏出登记表（tappables.dart 的
/// `expectFitsViewport` 会就此报错）。日志页与 AI 页的内容尤其长，故取 1600。
///
/// ## 有些控件要先把界面填好才点得动
///
/// 登录要先把用户名与口令打进去，否则发出去的是一条空请求 —— 断言不出「填的
/// 值真的送出去了」。这类铺垫放在 [Screen.open] 里，每次点按都从它重来。
library;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/session/session.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/pages/ai_page.dart';
import 'package:pandora_actions/field/pages/calendar_page.dart';
import 'package:pandora_actions/field/pages/home_page.dart';
import 'package:pandora_actions/field/pages/journal_page.dart';
import 'package:pandora_actions/field/pages/profile_page.dart';

import 'support/fake_api.dart';
import 'support/field_server.dart';
import 'support/tappables.dart';

/// 手机竖屏的视口：逻辑 360 × 1600（物理 1080 × 4800，dpr 3）。
const Size _viewport = Size(1080, 4800);
const double _dpr = 3;

final DateTime _today = today;

void main() {
  // 会话恢复读的是安全存储；没有假实现时那次读取会抛、被吞掉。默认给空的，
  // 需要「已登录」的界面自己往里放令牌。
  setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

  _shellScreens();
  _loginScreens();
  _calendarScreens();
  _journalScreens();
  _editorScreens();
  _aiScreens();
  _profileScreens();
}

// ── 开界面用的几块料 ──────────────────────────────────────────────

Future<void> _pump(WidgetTester tester, Session session, Widget page) =>
    pumpPage(tester, session, page, size: _viewport, devicePixelRatio: _dpr);

/// 「这个界面上没有藏在可点行里的按钮」—— 绝大多数界面都是这样。
const Map<String, String> _noNested = <String, String>{};

/// 日志面上那几行任务：展开之后里面的「打开任务详情」藏在整行的可点区里
/// （见 tappables.dart 的 `nestedControls`）。它由「容器镜像归属改造」那一条
/// 顺手点掉，故点名册上把它挂在那一行名下。
const Map<String, String> _journalRowNested = <String, String>{
  '打开任务详情': '容器镜像归属改造',
};

/// 直接挂某一页（不经外壳）。页面自带 `Scaffold`，故不必再包一层。
Screen _page(
  String id,
  Widget Function() build, {
  FakeApi Function()? api,
  Future<void> Function(WidgetTester tester)? after,
  Map<String, String> nested = _noNested,
}) =>
    Screen(nested: nested,
      id: id,
      api: api ?? () => FakeApi(fallback: fieldHandler()),
      open: (tester, session) async {
        await _pump(tester, session, build());
        if (after != null) await after(tester);
      },
    );

/// 走真入口：`FieldApp` 自己建会话、自己恢复。要先把令牌放进假存储，
/// 否则恢复完是未登录，redirect 会把人送到登录页。[token] 传 null 即未登录。
///
/// **[tour] 为真时先把五个入口走一遍**（最后停在主页）。这件事不是可选的：
/// 外壳把五页保活在同一棵 `IndexedStack` 里，而主页 / 视图 / 我的这三页要等
/// 自己被选中才开始取数（`didChangeDependencies` 里问 `Visibility.of`），
/// 没走这一趟它们就一直停在加载态 —— 转圈动画停不下来（`Visibility.maintain`
/// 不关 ticker），于是外壳上任何 `pumpAndSettle` 都等不到头（见
/// tappables.dart 的 `settleOrCap`）。走完这一趟，五页都取过数了，外壳才安得
/// 下来，coverScreen 里那些点按才推得动帧。
Future<void> _openFieldApp(
  WidgetTester tester, {
  String at = '/',
  String? token = 'tok-field',
  bool tour = false,
}) async {
  FlutterSecureStorage.setMockInitialValues(
    token == null ? <String, String>{} : <String, String>{'pandora.token': token},
  );
  tester.view.physicalSize = _viewport;
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(FieldApp(initialLocation: at));
  await settleOrCap(tester);
  if (!tour) return;
  for (final label in <String>['视图', '日志', 'AI 分析', '我的', '主页']) {
    await tester.tap(_destination(label));
    await settleOrCap(tester);
  }
}

/// 底部导航上的某一格。按标签现查 —— 页面上还有同名的 AppBar 标题，
/// `find.text` 会连它一起命中。
Finder _destination(String label) => find.byWidgetPredicate(
      (widget) => widget is NavigationDestination && widget.label == label,
    );

/// 一条**第一次失败、之后成功**的路由：用来验「重试」真的重取了一次，而且
/// 取到之后界面确实换了 —— 与「只失败、点几次都一样」是两回事，两者都要有。
FakeApi _failsOnce(
  String method,
  String path,
  int status,
  String message,
  Object? data, {
  FakeApi Function()? api,
}) {
  var attempts = 0;
  return (api?.call() ?? FakeApi(fallback: fieldHandler()))
    ..on(method, path, (call) {
      attempts++;
      return attempts == 1 ? failJson(status, message) : okJson(data);
    });
}

/// 一台「新建真的落下来」的假服务端。
///
/// `POST /api/tasks` 把送来的那条收下（用 field_server 的 [createdTaskJson] 补
/// 上只有服务端才定的那几项），此后 `GET /api/journals/tasks` 就带上它 ——
/// 「保存后退回任务面，新建的那条在列表里」这条断言才有东西可验。列表由服务端
/// 现算（基线 + 新建的），客户端那边一条都没插过。
FakeApi _creatingApi() {
  final created = <Object?>[];
  return FakeApi(fallback: fieldHandler())
    ..on('POST', '/api/tasks', (call) {
      final task = createdTaskJson(call.json);
      created.add(task);
      return okJson(task);
    })
    ..on('GET', '/api/journals/tasks', (_) {
      final base = allTasksJson()['data']! as List<Object?>;
      return okJson(<Object?>[...base, ...created]);
    });
}

/// 一屏「自己创建的那条任务」的任务详情：先翻到任务面，再点进「导出功能」。
///
/// 「标记完成 / 重新打开」只在**当前用户是创建者**时出现，故与这一条能力有关的
/// 三屏都得从这一条进 —— 基线的三条任务里只有它是「个人」（「来源」是服务端按
/// 「创建者是不是发起这次请求的人」现判的，见 field_server 的 [task]）。其余
/// 两条都是老总派的，点进去看不见那颗按钮（那一态由上面那屏「日志页 · 任务详情」
/// 管着）。
///
/// **为什么按状态分屏**：这两个方向不会同时出现 —— 任务开着只有「标记完成」，
/// 关着只有「重新打开」。枚举只做一遍、做在界面安顿下来那一刻，看不见的按钮
/// 既不在清单里、也没人点得着。故与「视图 · 翻过月」同一种做法：把界面**开到
/// 它出现的那一态**再数。
Screen _mineDetailScreen(String id, FakeApi Function() api) => Screen(
      nested: _noNested,
      id: id,
      api: api,
      open: (tester, session) async {
        await _pump(tester, session, const FieldJournalPage());
        await _tapId(tester, _flipId());
        await _tapId(tester, '导出功能');
      },
    );

/// 一台「标记完成 / 重新打开真的算数」的假服务端。
///
/// 关键在**有状态**：那两个动作改的是这一条任务自己，之后 `GET /api/tasks/2`
/// 与外层的 `GET /api/journals/tasks` 都得照新的样子回 —— 不然「成功后重取」
/// 这条断言不出任何东西：重取是重取了，拿回来的却还是老样子，看不出区别。
/// 界面上的状态因此**只可能来自服务端**，客户端本地改没改一目了然。
///
/// [closed] 给的是初态（开着 / 已关闭，两个方向各一屏）；[refuse] 让服务端把
/// 那个动作拒掉 —— 这正是「显隐便利」与「权限判定」交界上的那一态：数据说这条
/// 是我创建的（按钮因此摆了出来），服务端却说我做不了这件事。
FakeApi _finishingApi({bool closed = false, bool refuse = false}) {
  var finished = closed;
  Map<String, Object?> mine() => task(
        2,
        '导出功能',
        '低',
        '个人',
        creator: '我',
        creatorId: 2,
        status: finished ? '已关闭' : '进行中',
        // 关闭时间与状态一起给 —— 两者打架时界面上会同时出现「进行中」与
        // 「关闭于」，看不出是哪一边错了。
        finishedAt: finished ? '2026-09-23T21:30:00' : null,
      );

  return FakeApi(fallback: fieldHandler())
    ..on('POST', '/api/tasks/2/finish', (_) {
      if (refuse) return failJson(403, '只有任务的创建者能标记完成');
      finished = true;
      return okJson(mine());
    })
    ..on('POST', '/api/tasks/2/reopen', (_) {
      if (refuse) return failJson(403, '只有任务的创建者能重新打开');
      finished = false;
      return okJson(mine());
    })
    // 动作成功后重取的那一条。
    ..on('GET', '/api/tasks/2', (_) => okJson(mine()))
    // 外层那份清单：只把这一条换成此刻的样子，其余照旧。
    ..on('GET', '/api/journals/tasks', (_) => okJson(<Object?>[
          for (final item in allTasksJson()['data']! as List<Object?>)
            (item as Map<String, Object?>)['id'] == 2 ? mine() : item,
        ]));
}

/// 下拉菜单里点某一项。
///
/// 泛型下拉把**全部候选项**都摊在树里、只让选中那个可见，故 `find.text` 会连
/// 看不见的那些一起命中；菜单拉起来之后新铺的那一份在最后，`.last` 取的就是
/// 它。与 admin 那份用例同一个写法。
Future<void> _pickFromMenu(WidgetTester tester, String item) async {
  final option = find.text(item);
  if (option.evaluate().isEmpty) {
    throw StateError('下拉菜单里没有「$item」。'
        '此刻页面上的字：${visibleTexts(tester).join(' / ')}');
  }
  await tester.tap(option.last);
  await tester.pumpAndSettle();
}

/// 按标识点一下 —— 只给 [Screen.open] 里「走到这一层」用。
///
/// 登记表里的点按由 coverScreen 自己完成，那里点的必然是登记过的那个控件；
/// 这里点的是「为了走到某层」的过路动作，故按标识现查，查不到就报错并把
/// 手边有哪些控件列出来。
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
/// 输入框里的内容是 `EditableText`，不是 `Text`，`textOnTop` 找不到它；编辑器
/// 又是压在下层页面之上的，页面上的字也读不着。故只能这样读。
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

/// 断言此刻没有弹层开着（引用任务那个 `showModalBottomSheet`）。
void _expectNoSheet(WidgetTester tester) =>
    expect(find.byType(BottomSheet), findsNothing, reason: '弹层没关');

/// 挑任务弹层里某一项那一行的勾选态。
///
/// 「点一下之后勾上没有」只能这样读 —— 界面上没有别的痕迹（`已选 N 项`只说明
/// 总数，勾错了人看不出来）。
CheckboxListTile _pickerTile(WidgetTester tester, String name) =>
    tester.widget<CheckboxListTile>(
      find.byWidgetPredicate((widget) =>
          widget is CheckboxListTile &&
          widget.title is Text &&
          (widget.title as Text).data == name),
    );

/// 挑关联人弹层里某个人那一行的勾选态。
///
/// 与 [_pickerTile] 同一件事，但那一行按不了 `title is Text` 认：这一行的标题
/// 要能横向拖看全名（design-language 的头一条），故它是个 `DragText`（共用件，
/// 见 lib/core/widgets/drag_text.dart），标题不是裸 `Text`。改按人名反查所在
/// 的那一行。
CheckboxListTile _memberTile(WidgetTester tester, String name) =>
    tester.widget<CheckboxListTile>(
      find
          .ancestor(
            of: find.text(name),
            matching: find.byType(CheckboxListTile),
          )
          .first,
    );

/// 点引用任务标签上的那颗叉。
///
/// [tapControl] 点的是控件正中的命中点，对 `InputChip` 来说那是标签文字，
/// 而标签只有 `onDeleted`、没有 `onPressed`，正中点下去没反应。叉本身是标签
/// 可点区里的一个 `InkWell`，被枚举规则按下不表，故这里直接按图标找。
Future<void> _tapChipDelete(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(InputChip, label);
  expect(chip, findsOneWidget, reason: '没有「$label」这个标签');
  await tester.tap(find.descendant(of: chip, matching: find.byType(Icon)).first);
  await tester.pumpAndSettle();
}

/// 页面上此刻有某个字 —— 断言「跳没跳到、还在不在」都走它。
void _expectShown(String text) =>
    expect(textOnTop(text), findsOneWidget, reason: '页面上没有「$text」');

void _expectGone(String text) =>
    expect(textOnTop(text), findsNothing, reason: '页面上还有「$text」');

/// 页面上此刻有某个 tooltip —— 只有带 `IconButton.tooltip` 的那几颗按钮走它。
///
/// 那一类按钮在登记表里的名字就是 tooltip 原文（[labelOf] 读的是
/// `IconButton.tooltip`），但页面上并不存在同名的 `Text`，故「点完之后它出现了／
/// 消失了」必须按 tooltip 找，见 [tooltipOnTop]。
void _expectTip(String message) =>
    expect(tooltipOnTop(message), findsOneWidget, reason: '页面上没有「$message」提示');

void _expectNoTip(String message) =>
    expect(tooltipOnTop(message), findsNothing, reason: '页面上还有「$message」提示');

/// 日志页那一行日期：`2026-09-23 周三`，是今天就再缀一句。
String _dateLine(DateTime date) {
  final base = '${dateText(date)} ${weekdayNameOf(date)}';
  return date == _today ? '$base · 今天' : base;
}

// ── 员工端外壳与主页 ─────────────────────────────────────────────

void _shellScreens() {
  final shell = Screen(nested: _noNested,
    id: '员工端外壳与主页',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async => _openFieldApp(tester, tour: true),
  );
  coverScreen(shell, <Coverage>[
    Coverage('主页', '它已经是当前页，点它停在主页（跳转能力由同排另四格覆盖）',
        (c) async {
      _expectShown('他人派发 · 高');
    }),
    Coverage('视图', '切到视图页（日历）', (c) async {
      _expectShown('${_today.year}.${_two(_today.month)}');
      _expectTip('上个月');
    }),
    Coverage('日志', '切到日志页（日志面）', (c) async {
      _expectShown('日志原文');
      _expectShown(_dateLine(_today));
    }),
    Coverage('AI 分析', '切到 AI 分析页', (c) async {
      _expectShown('客观数据');
      _expectShown('画像');
    }),
    Coverage('我的', '切到我的页', (c) async {
      _expectShown('修改个人信息');
      _expectShown('统计');
    }),
    Coverage('刷新', '把四格重新取一次（这一版不自己分桶，分桶由服务端给）',
        (c) async {
      // 外壳里这是**第三次**：头一次是首取，第二次是走完五个入口回到主页时
      // 「重新可见即刷新」自己又取的那一次（见 home_page.dart 的 cameBack）。
      expect(c.api.count('GET', '/api/tasks/home'), 3);
    }),
    ..._homeBody(),
  ]);

  // 四格点进去是同一个页面、同一种行，故只登记「他人派发 · 高」那一格。
  final panel = Screen(nested: _noNested,
    id: '板块内容页',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _openFieldApp(tester, tour: true);
      await _tapId(tester, '他人派发 · 高');
    },
  );
  coverScreen(panel, <Coverage>[
    Coverage('Back', '退回主页', (c) async {
      _expectShown('他人派发 · 低');
      _expectShown('他人派发 · 高');
    }),
    Coverage('容器镜像归属改造', '点一行弹出那一行的展开层（与主页上同一种行）：详情与'
        '日志条。这一屏的任务来自 /api/tasks，那份数据里没有 detail，故详情写'
        '「无详情」；日志条是点开时才单独取的', (c) async {
      _expectShown('点任意处收起');
      _expectShown('无详情');
      _expectShown('日志条：2 条');
      _expectShown('改完了 image_id 的解析');
      expect(c.api.called('GET', '/api/tasks/1/entries'), isTrue,
          reason: '没去取这一项的日志条');
    }),
  ]);

  final homeFail = _page(
    '主页 · 取数失败',
    () => const FieldHomePage(),
    api: () => _failsOnce('GET', '/api/tasks/home', 500, '取主页时服务端出错',
        homeJson()['data']),
  );
  coverScreen(homeFail, <Coverage>[
    Coverage('刷新', '失败态下 AppBar 那颗也点得动：静默重取一次（不摆加载态），'
        '取到了就换成四格', (c) async {
      _expectShown('他人派发 · 高');
      _expectGone('取主页时服务端出错');
      expect(c.api.count('GET', '/api/tasks/home'), 2);
    }),
    Coverage('重试', '同样是把四格重新取一次，取到了就换成四格', (c) async {
      _expectShown('他人派发 · 高');
      _expectGone('取主页时服务端出错');
      expect(c.api.count('GET', '/api/tasks/home'), 2);
    }),
  ]);

  // 展开得出来、日志条取不到的那一态：多一颗「重试」，它嵌在整行的可点区里
  // （枚举规则把可点祖先之下的控件算作那一行的内部实现），故在这一条里单点。
  final entriesFail = _page(
    '主页 · 日志条取数失败',
    () => const FieldHomePage(),
    api: () => _failsOnce('GET', '/api/tasks/1/entries', 500, '取日志条时服务端出错',
        entriesJson()['data']),
  );
  coverScreen(entriesFail, <Coverage>[
    Coverage('刷新', '静默重取四格，日志条那一态不受影响（还要点展开才取）',
        (c) async {
      expect(c.api.count('GET', '/api/tasks/home'), 2);
      _expectShown('他人派发 · 高');
    }),
    ..._homeBody(entriesFail: true),
  ]);
}

/// 主页正文那一组可点控件：四格标题 + 三条任务行。
///
/// 外壳里的主页与直接挂起来的主页是同一份版式与行为，故共用这一份登记。
/// [entriesFail] 用于「日志条取不到」那一态：任务行里多一颗重试。
List<Coverage> _homeBody({bool entriesFail = false}) => <Coverage>[
      Coverage('他人派发 · 高', '进这一格的完整内容：只有高优先级的公司任务',
          (c) async {
        _expectShown('他人派发 · 高');
        _expectShown('容器镜像归属改造');
        _expectGone('日报汇总');
        _expectGone('导出功能');
        expect(c.api.called('GET', '/api/tasks'), isTrue,
            reason: '完整内容要另取一次 /api/tasks');
      }),
      Coverage('他人派发 · 低', '进这一格的完整内容：只有低优先级的公司任务',
          (c) async {
        _expectShown('日报汇总');
        _expectGone('容器镜像归属改造');
        _expectGone('导出功能');
      }),
      Coverage('自己创建 · 高', '这一格是空的，进完整内容也是一条都没有',
          (c) async {
        _expectShown('该板块暂无任务');
      }),
      Coverage('自己创建 · 低', '进这一格的完整内容：只有我自己创建的低优先级任务',
          (c) async {
        _expectShown('导出功能');
        _expectGone('容器镜像归属改造');
        _expectGone('日报汇总');
      }),
      if (entriesFail)
        Coverage('容器镜像归属改造', '自该行起弹出高层图层；取日志条失败了就在图层里摆出那句话'
            '与一颗重试。那颗重试嵌在整行的可点区里，故在这里单点它 —— 取到了就换成日志条',
            (c) async {
          _expectShown('取日志条时服务端出错');
          _expectShown('重试');
          await c.tester.tap(find.widgetWithText(TextButton, '重试'));
          await c.tester.pumpAndSettle();
          _expectShown('改完了 image_id 的解析');
          _expectGone('取日志条时服务端出错');
          expect(c.api.count('GET', '/api/tasks/1/entries'), 2);
        })
      else
        Coverage('容器镜像归属改造', '点这一行，自该行起弹出高层图层（覆满屏幕、点任意处'
            '收起）：详情、各项元数据，外加这一项的日志条。收起是整层的 '
            'GestureDetector，不是一颗按钮（见 tappables.dart 里为什么不分它），'
            '故顺手在空处点一下，把「点任意处收起」也验了',
            (c) async {
          _expectShown('点任意处收起');
          _expectShown('按 image_id 解析镜像');
          _expectShown('日志条：2 条');
          _expectShown('改完了 image_id 的解析');
          expect(c.api.count('GET', '/api/tasks/1/entries'), 1,
              reason: '展开时才取日志条，取一次就留着');
          await c.tester.tapAt(const Offset(180, 1400));
          await c.tester.pumpAndSettle();
          _expectGone('点任意处收起');
          _expectShown('他人派发 · 高');
        }),
      Coverage('日报汇总', '同一层：没有日志条的任务也照常展开，只不摆日志条那一块',
          (c) async {
        _expectShown('点任意处收起');
        _expectShown('日志条：0 条');
        _expectGone('日志条');
        expect(c.api.called('GET', '/api/tasks/3/entries'), isTrue);
      }),
      Coverage('导出功能', '同一层：这一条连详情都没有，写「无详情」而不是留白',
          (c) async {
        _expectShown('点任意处收起');
        _expectShown('无详情');
        _expectShown('日志条：0 条');
      }),
    ];

// ── 登录页 ───────────────────────────────────────────────────────

void _loginScreens() {
  final ok = Screen(nested: _noNested,
    id: '员工端登录页 · 口令正确',
    api: () => FakeApi(fallback: fieldHandler()),
    // 点下去就落进外壳，而外壳里有转不完的圈（见 [_openFieldApp]），
    // 故这里不能等它彻底安定。
    settles: false,
    open: (tester, session) async {
      await _openFieldApp(tester, token: null);
      _expectShown('员工端');
      await _type(tester, '用户名', 'zhangsan');
      await _type(tester, '口令', 'zhaomi');
    },
  );
  coverScreen(ok, <Coverage>[
    Coverage('登录', '把填的这两个值送 POST /api/auth/login，成功后会话生效、'
        'redirect 把人送进外壳主页', (c) async {
      final call = c.api.lastCall('POST', '/api/auth/login');
      expect(call, isNotNull, reason: '没发出登录请求');
      expect(call!['username'], 'zhangsan');
      expect(call['password'], 'zhaomi');
      _expectShown('他人派发 · 高');
      _expectGone('登录');
    }),
  ]);

  final wrong = Screen(nested: _noNested,
    id: '员工端登录页 · 口令不对',
    api: () => FakeApi(
      fallback: fieldHandler(overrides: {
        'POST /api/auth/login': failJson(401, '用户名或口令不正确'),
      }),
    ),
    open: (tester, session) async {
      await _openFieldApp(tester, token: null);
      await _type(tester, '用户名', 'zhangsan');
      await _type(tester, '口令', '猜的');
    },
  );
  coverScreen(wrong, <Coverage>[
    Coverage('登录', '服务端拒绝时留在登录页并给出错误文案，不跳进外壳', (c) async {
      _expectShown('登录失败');
      _expectShown('员工端');
      _expectGone('他人派发 · 高');
      // 口令错与「服务端说的那句话」不是一回事，见报告里的不一致一条：
      // 非 2xx 的响应体到不了 Session.login，故界面上一律是「登录失败」。
      _expectGone('用户名或口令不正确');
    }),
  ]);
}

// ── 视图（日历） ─────────────────────────────────────────────────

void _calendarScreens() {
  final month = _page('视图', () => const FieldCalendarPage());
  coverScreen(month, _monthFace());

  // 首取失败的那一屏：整月网格照旧铺着（网格不依赖取数结果），故除了多一颗
  // 「重试」，可点的东西与上面一模一样。
  final monthFail = _page(
    '视图 · 取数失败',
    () => const FieldCalendarPage(),
    api: () => _failsOnce('GET', '/api/tasks/calendar', 500, '取月历时服务端出错',
        calendarJson()['data']),
  );
  coverScreen(monthFail, <Coverage>[
    ..._monthFace(),
    Coverage('重试', '把本月重新取一次，取到了就换成整月网格', (c) async {
      _expectTip('上个月');
      _expectGone('取月历时服务端出错');
      _expectGone('重试');
      expect(c.api.count('GET', '/api/tasks/calendar'), 2);
    }),
  ]);

  // 打开就翻了月的那一屏。存在的唯一理由：这一页上有颗「回到本月」，而它
  // **只在不在当月时才摆出来** —— 别的那几屏打开时都在当月，枚举规则看不见
  // 它，它就会永远没人点、也不进任何一张登记表。翻过月再枚举，它就与别的
  // 控件一样摆在那儿了。
  final otherMonth = _page(
    '视图 · 翻过月',
    () => const FieldCalendarPage(),
    after: (tester) => _tapId(tester, '上个月'),
  );
  coverScreen(
    otherMonth,
    _monthFace(
      shown: DateTime(_today.year, _today.month - 1, 1),
      // 打开时那一翻也算一次取数。
      loads: 2,
    ),
  );

  // 日视图本身也是一层（点某一天推进去的那一层）。它整屏只有一颗返回，
  // 但**不能因此不数它** —— 那正是「后来新加了一颗按钮没人管」的入口。
  final day = Screen(nested: _noNested,
    id: '日视图',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldCalendarPage());
      await _tapId(tester, '${_today.day}');
    },
  );
  coverScreen(day, <Coverage>[
    Coverage('Back', '退出日视图，回到整月网格', (c) async {
      _expectShown('${_today.year}.${_two(_today.month)}');
      expect(textOnTop(_dayViewHeader(_today)), findsNothing,
          reason: '还停在日视图上');
    }),
  ]);
}

/// 日视图正文顶上那句话：`2026 年 9 月 23 日 · 共 1 项任务`。
String _dayViewHeader(DateTime date) =>
    '${date.year} 年 ${date.month} 月 ${date.day} 日 · 共 1 项任务';

/// 翻月之后，「回到本月」该在还是该收：翻到的正是当月时就收起来。
void _expectBackToThisMonth(DateTime shownMonth) {
  final isCurrent =
      shownMonth.year == _today.year && shownMonth.month == _today.month;
  if (isCurrent) {
    _expectGone('回到本月');
  } else {
    _expectShown('回到本月');
  }
}

/// 整月网格那一屏上此刻能点到的东西（取数成没成都一样）。
///
/// [shown] 是网格**此刻显示的是哪个月** —— 打开就翻了月的那一屏要传进来。格的
/// 日号随它变（八月多一天），标题与「回到本月」的有无也跟着变。
///
/// [loads] 是这一屏安顿下来时已经取过几次月历 —— 打开时先翻了一次月的那一屏
/// 比别的屏多一次，故次数按它算，不能写死。
List<Coverage> _monthFace({DateTime? shown, int loads = 1}) {
  final month = shown ?? _today;
  final isCurrent = month.year == _today.year && month.month == _today.month;
  final daysOfMonth =
      DateTime(month.year, month.month + 1, 0).day; // 0 号即本月最后一天
  return <Coverage>[
    Coverage('刷新', '把本月再取一次', (c) async {
      expect(c.api.count('GET', '/api/tasks/calendar'), loads + 1);
    }),
    Coverage('上个月', '翻到上个月：标题换了、旧数据不再对应当前标题',
        (c) async {
      final prev = DateTime(month.year, month.month - 1, 1);
      _expectShown('${prev.year}.${_two(prev.month)}');
      _expectBackToThisMonth(prev);
      expect(c.api.count('GET', '/api/tasks/calendar'), loads + 1);
    }),
    Coverage('下个月', '翻到下个月', (c) async {
      final next = DateTime(month.year, month.month + 1, 1);
      _expectShown('${next.year}.${_two(next.month)}');
      _expectBackToThisMonth(next);
    }),
    // 「回到本月」只在**不在当月**时才摆出来，故它是本页唯一一颗「打开时还
    // 看不见」的按钮：只有翻过月的那一屏（下一条）上它才在，也才点得到。
    if (!isCurrent)
      Coverage('回到本月', '一下跳回当月：标题换回当月，这颗自己收起来',
          (c) async {
        _expectShown('${_today.year}.${_two(_today.month)}');
        _expectGone('回到本月');
        expect(c.api.count('GET', '/api/tasks/calendar'), loads + 1);
      }),
    // 整月网格里每一格都点一遍：本月的格子都进得去日视图，标题是那一天。
    // 日视图自己再取一次本月（与上面那一屏取数失败与否无关）。
    for (var day = 1; day <= daysOfMonth; day++)
      Coverage('$day', '点这一格进 $day 日的日视图', (c) async {
        final date = DateTime(month.year, month.month, day);
        _expectShown('${date.month} 月 ${date.day} 日 ${weekdayNameOf(date)}');
        if (date == _today) {
          // 只有今天有任务。标题与计数是**同一颗 Text**（'… 日 · 共 1 项任务'），
          // 故按整句断言。
          _expectShown(_dayViewHeader(date));
          _expectShown('容器镜像归属改造');
        } else {
          _expectShown('这一天没有任务');
        }
      }),
  ];
}

// ── 日志页 ───────────────────────────────────────────────────────

/// 日志面日期条上那几条 —— 与这一天写没写日志无关，永远在。
///
/// 与日期相关的断言按 [date]（打开时是哪一天）算 —— 同一个界面在「今天」与
/// 「前一天」两种状态下摆出的控件不同（后一天 / 回到今天），故由这个函数
/// 按日期生成，界面那边只管传进来。[hasJournal] 为假时没有那颗铅笔（没有
/// 日志就没有「改这一天的日志」）。
List<Coverage> _journalDateBar(DateTime date, {bool hasJournal = true}) {
  final back = DateTime(date.year, date.month, date.day - 1);
  final isToday = date == _today;
  return <Coverage>[
    Coverage('前一天', '往前翻一天，日期条与日志都换到那一天', (c) async {
      _expectShown(_dateLine(back));
      _expectTip('回到今天');
      // 「前一天」这一屏打开时已经替我们翻过一次（见 Screen.open），
      // 故取数次数比「今天」那一屏多一次。
      expect(c.api.count('GET', '/api/journals'), isToday ? 2 : 3);
    }),
    if (!isToday)
      Coverage('后一天', '往后翻一天', (c) async {
        final forward = DateTime(date.year, date.month, date.day + 1);
        _expectShown(_dateLine(forward));
      }),
    if (!isToday)
      Coverage('回到今天', '不管翻到哪天，一下回到今天（回了今天这颗就收起来）',
          (c) async {
        _expectShown(_dateLine(_today));
        _expectNoTip('回到今天');
      }),
    Coverage('历史日志', '进历史日志页', (c) async {
      _expectShown('历史日志');
      _expectShown('第 1 天的日志摘要');
    }),
    if (hasJournal)
      Coverage('编辑这一天的日志~1', '日期条上那个铅笔：进编辑器，且这一天已有的原文回填进去',
          (c) async {
        _expectShown('编辑这一天的日志');
        expect(_fieldText(c.tester, '当天的工作'), '重构了容器镜像归属的取数路径。');
      }),
  ];
}

/// 日志面正文里的全部控件：正文下那颗「编辑」+ 与我相关的三项任务。
List<Coverage> _journalBody(DateTime date) => <Coverage>[
      _journalBodyEdit(),
      Coverage('容器镜像归属改造', '点这一行就地展开：本页日志拆给它的日志条。'
          '展开后那颗「打开任务详情」也在这里点一下（它嵌在整行的可点区里，'
          '枚举规则把可点祖先之下的控件算作那一行的内部实现，故不单列一条）',
          (c) async {
        _expectShown('本页日志拆出的日志条');
        _expectShown('改完了 image_id 的解析');
        _expectShown('补了快照回落');
        _expectShown('打开任务详情');
        await c.tester.tap(find.widgetWithText(TextButton, '打开任务详情'));
        await c.tester.pumpAndSettle();
        _expectShown('进度 ×2');
        _expectShown('改完了 image_id 的解析');
      }),
      Coverage('日报汇总', '这一项本页没拆到，展开说清为什么空着', (c) async {
        _expectShown('这条日志没有拆到这项任务。');
        _expectShown('打开任务详情');
      }),
      Coverage('导出功能', '同上，另一项也是这个形态', (c) async {
        _expectShown('这条日志没有拆到这项任务。');
      }),
    ];

/// 正文下面那颗「编辑这一天的日志」按钮。
///
/// 单独摘出来是因为「任务取数失败」那一屏上正文还在、任务行被「重试」顶掉了，
/// 那颗按钮照样要登记。
Coverage _journalBodyEdit() => Coverage(
      '编辑这一天的日志~2',
      '正文下那个按钮：同一个编辑器，同一个回填',
      (c) async {
        _expectShown('编辑这一天的日志');
        expect(_fieldText(c.tester, '未来的计划'), '明天把快照回落的边界补上。');
      },
    );

void _journalScreens() {
  final todayScreen = Screen(nested: _journalRowNested,
    id: '日志页',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
    },
  );
  coverScreen(todayScreen, <Coverage>[
    ..._journalDateBar(_today),
    ..._journalBody(_today),
    _flipCoverage(),
  ]);

  // 翻到前一天之后才出现的两颗：后一天、回到今天（今天那一头上没有它们）。
  final back = DateTime(_today.year, _today.month, _today.day - 1);
  final pastDay = Screen(nested: _journalRowNested,
    id: '日志页 · 前一天',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, '前一天');
    },
  );
  coverScreen(pastDay, <Coverage>[
    ..._journalDateBar(back),
    ..._journalBody(back),
    _flipCoverage(),
  ]);

  // 任务面：右下角翻过来之后的那一面。
  final taskFace = Screen(nested: _noNested,
    id: '日志页 · 任务面',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, _flipId());
    },
  );
  coverScreen(taskFace, <Coverage>[
    _flipCoverage(back: true),
    Coverage('新建任务', '任务面右上角那颗 ＋：进新建任务表单（还没保存，故不发创建请求）',
        (c) async {
      _expectShown('新建任务');
      _expectShown('任务名');
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
    Coverage('容器镜像归属改造', '进任务详情：这一项名下两条日志条', (c) async {
      _expectShown('进度 ×2');
      _expectShown('改完了 image_id 的解析');
    }),
    Coverage('日报汇总', '进任务详情：一项日志条都没有的任务照实说空', (c) async {
      _expectShown('进度 ×0');
      _expectShown('这项任务下还没有日志条。日志被拆解时挂到哪个任务下，日志条就出现在哪里。');
    }),
    Coverage('导出功能', '进任务详情：同上', (c) async {
      _expectShown('进度 ×0');
    }),
  ]);

  // 新建任务表单：任务面上那颗 ＋ 推进去的那一层。它自己取两份取值集合
  // （优先级、候选关联人），故单独一屏。
  final createTask = Screen(nested: _noNested,
    id: '日志页 · 新建任务',
    api: _creatingApi,
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, _flipId());
      await _tapId(tester, '新建任务');
      // 先把任务名填上：不然「保存」那条断言不出「填的值真的送出去了」。
      await _type(tester, '任务名', '归档旧任务');
    },
  );
  coverScreen(createTask, <Coverage>[
    Coverage('Back', '不建就退出去：一个字都不上送，回到任务面原来那一态', (c) async {
      _expectShown('我的任务');
      _expectGone('任务名');
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
    Coverage('低', '紧急程度默认取服务端给的集合里最后一档（高、低里的「低」）；选「高」后框里随之变',
        (c) async {
      await _pickFromMenu(c.tester, '高');
      _expectShown('高');
      _expectGone('低');
    }),
    Coverage('指定关联人', '打开挑人弹层：候选就是服务端给的那份名单', (c) async {
      _expectShown('关联人（多对多）');
      _expectShown('已选 0 人 / 共 3 人');
    }),
    Coverage('开始时间·icon:event', '走系统日期/时刻选择器（选择器本身是系统界面，这里只验它被叫起来了）',
        (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('截止时间·icon:event', '同上', (c) async {
      expect(find.byType(DatePickerDialog), findsOneWidget);
    }),
    Coverage('保存', '把填的送 POST /api/tasks；服务端收下即返回，页面随之退回任务面'
        '并重取一次列表 —— 新建的那条出现在里面（不在本地插一条，口径只归服务端）',
        (c) async {
      final call = c.api.lastCall('POST', '/api/tasks');
      expect(call, isNotNull, reason: '没发出创建请求');
      expect(call!['name'], '归档旧任务');
      expect(call['priority'], '低');
      expect(call['assigneeIds'], isEmpty);
      _expectGone('保存');
      _expectShown('我的任务');
      _expectShown('归档旧任务');
      expect(c.api.count('GET', '/api/journals/tasks'), 2);
    }),
  ]);

  // 挑关联人的弹层。候选**一个都不筛** —— 名单里有当前登录的张三本人：
  // 谁能被指派由服务端定，员工端不自己造第二条可见范围。
  final createAssignees = Screen(nested: _noNested,
    id: '日志页 · 新建任务 · 选关联人',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, _flipId());
      await _tapId(tester, '新建任务');
      await _tapId(tester, '指定关联人');
      // 先勾一个：这样「完成」点下去时手上有改动，「选中的带回表单」才有
      // 东西可验。
      await _tapId(tester, '李四');
    },
  );
  coverScreen(createAssignees, <Coverage>[
    Coverage('李四', '开场就勾上的人：点一下取消他（1 人 → 0 人）', (c) async {
      expect(_memberTile(c.tester, '李四').value, isFalse);
      _expectShown('已选 0 人 / 共 3 人');
    }),
    Coverage('张三', '本人也在候选里（名单原样用）：勾上他既是「自己给自己派活」，'
        '也是多对多的第二个。这一层由服务端判，客户端不拦也不预先滤掉',
        (c) async {
      expect(_memberTile(c.tester, '张三').value, isTrue);
      _expectShown('已选 2 人 / 共 3 人');
    }),
    Coverage('老总', '同上（1 人 → 2 人）', (c) async {
      expect(_memberTile(c.tester, '老总').value, isTrue);
      _expectShown('已选 2 人 / 共 3 人');
    }),
    Coverage('完成', '选中的带回表单：那颗按钮上的数字跟着变', (c) async {
      _expectNoSheet(c.tester);
      _expectShown('关联人 1 人');
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
  ]);

  // 取值集合取不到：不摆表单，只摆服务端那句话与一颗重试。
  //
  // 这不是「兜底」的反面 —— 优先级是必填项，没有取值集合就填不出一个合法的
  // 请求；而摆一张填不了的表单，比把服务端那句话原样说出来更坏。
  final createFail = _page(
    '日志页 · 新建任务 · 取数失败',
    () => const FieldJournalPage(),
    api: () => _failsOnce('GET', '/api/meta/task-priorities', 500, '取优先级时服务端出错',
        taskPrioritiesJson()['data']),
    after: (tester) async {
      await _tapId(tester, _flipId());
      await _tapId(tester, '新建任务');
    },
  );
  coverScreen(createFail, <Coverage>[
    Coverage('Back', '不建就退出去：不发创建请求，回到任务面', (c) async {
      _expectShown('我的任务');
      _expectGone('重试');
      expect(c.api.called('POST', '/api/tasks'), isFalse);
    }),
    Coverage('重试', '把取值集合再取一次；取到了才摆出表单（失败时摆的是服务端那句话，'
        '没有本地拼一句替代，也没有拿旧的一份顶上来）', (c) async {
      _expectShown('任务名');
      _expectGone('取优先级时服务端出错');
      expect(c.api.count('GET', '/api/meta/task-priorities'), 2);
    }),
  ]);

  // 任务详情自己也是一层（从任务面点一项推进去的那一层）。整屏只有一颗返回，
  // 但同样不能因此不数它 —— 那是「新加了一颗按钮没人管」最容易被漏掉的地方。
  //
  // 这一屏的任务是「容器镜像归属改造」，来源「公司」= 别人派给我的，故创建者
  // 那个动作**根本不摆出来**。摆出来的那一态另开三屏（见下）。
  final detail = Screen(nested: _noNested,
    id: '日志页 · 任务详情',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, _flipId());
      await _tapId(tester, '容器镜像归属改造');
    },
  );
  coverScreen(detail, <Coverage>[
    Coverage('Back', '退出任务详情，回到任务面', (c) async {
      _expectShown('我的任务');
      _expectShown('3 项');
      _expectGone('进度 ×2');
    }),
  ]);

  // 创建者的那个动作（规格 task-management「创建者标记完成」）。**不是创建者
  // 时它不出现**，故与「视图 · 翻过月」同一个道理：得把界面开到它出现的那一态
  // 去 —— 枚举只做一遍、做在界面安顿下来那一刻，看不见的按钮既不在清单里、
  // 也没人点得着。
  //
  // 这三屏的任务都是「导出功能」，它在基线数据里就是当前用户自己创建的那一条
  // （来源「个人」）。区别只在任务此刻关没关、以及服务端答不答应 ——
  // 「标记完成」与「重新打开」不会同时出现，各占一屏。
  final canFinish = _mineDetailScreen(
    '日志页 · 任务详情 · 我是创建者',
    () => _finishingApi(),
  );
  coverScreen(canFinish, <Coverage>[
    Coverage('Back', '退出任务详情，回到任务面', (c) async {
      _expectShown('我的任务');
      _expectGone('标记完成');
    }),
    Coverage('标记完成', '把这条任务标成完成：POST /api/tasks/2/finish。服务端收下后'
        '**重取**这条任务与外面那份清单（状态与关闭时间以服务端给的为准，本地'
        '一处都没改过），页面随之转成已关闭那一态 —— 这颗按钮自己也翻成'
        '「重新打开」', (c) async {
      expect(c.api.called('POST', '/api/tasks/2/finish'), isTrue,
          reason: '没发出标记完成的请求');
      expect(c.api.called('GET', '/api/tasks/2'), isTrue,
          reason: '成功后没有把这条任务重新取一次');
      _expectShown('已关闭');
      _expectShown('关闭于');
      _expectShown('重新打开');
      _expectGone('标记完成');
      expect(c.api.count('GET', '/api/journals/tasks'), 2,
          reason: '外层那份任务清单没有跟着重取');
    }),
  ]);

  final canReopen = _mineDetailScreen(
    '日志页 · 任务详情 · 已关闭',
    () => _finishingApi(closed: true),
  );
  coverScreen(canReopen, <Coverage>[
    Coverage('Back', '退出任务详情，回到任务面', (c) async {
      _expectShown('我的任务');
      _expectGone('重新打开');
    }),
    Coverage('重新打开', '把已关闭的那条再打开：走 /reopen（关闭与打开是同一件事'
        '的两个方向，接口也是两个），同样是重取之后才换样子', (c) async {
      expect(c.api.called('POST', '/api/tasks/2/reopen'), isTrue,
          reason: '没发出重新打开的请求');
      expect(c.api.called('GET', '/api/tasks/2'), isTrue,
          reason: '成功后没有把这条任务重新取一次');
      _expectShown('进行中');
      _expectShown('标记完成');
      _expectGone('重新打开');
      _expectGone('关闭于');
    }),
  ]);

  // 服务端拒绝那一态。这台假服务端在这一屏上**故意让两边不一致**：数据说这条
  // 是我创建的（按钮因此摆了出来），服务端却说我做不了这件事。要验的正是这条
  // 边界上的一句话 —— 摆不摆是客户端的便利，判得成判不成是服务端的事，被拒了
  // 就把服务端说那句话照实摆出来，状态一个字都不许本地改。
  final refused = _mineDetailScreen(
    '日志页 · 任务详情 · 服务端拒绝',
    () => _finishingApi(refuse: true),
  );
  coverScreen(refused, <Coverage>[
    Coverage('Back', '退出任务详情，回到任务面', (c) async {
      _expectShown('我的任务');
      _expectGone('只有任务的创建者能标记完成');
    }),
    Coverage('标记完成', '服务端 403 时把它那句话原样摆出来，任务仍是进行中 ——'
        '不兜底、不替服务端把状态改了、也不把上一次的那份数据换成一份假的',
        (c) async {
      _expectShown('只有任务的创建者能标记完成');
      _expectShown('进行中');
      _expectShown('标记完成');
      expect(c.api.called('GET', '/api/tasks/2'), isFalse,
          reason: '被拒之后不该再去重取这条任务');
      expect(c.api.called('POST', '/api/tasks/2/reopen'), isFalse);
    }),
  ]);

  final emptyDay = Screen(nested: _journalRowNested,
    id: '日志页 · 这一天没写日志',
    api: () => FakeApi(fallback: fieldHandler(journal: noJournalJson())),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
    },
  );
  coverScreen(emptyDay, <Coverage>[
    ..._journalDateBar(_today, hasJournal: false),
    Coverage('写日志', '这一天还没写：进的是「写」而不是「改」，两个框都是空的',
        (c) async {
      _expectShown('写这一天的日志');
      expect(_fieldText(c.tester, '当天的工作'), isEmpty);
      expect(_fieldText(c.tester, '未来的计划'), isEmpty);
    }),
    Coverage('容器镜像归属改造', '没写日志的这一行展开：说清条目为什么空着',
        (c) async {
      _expectShown('这一天还没有日志，也就还没有从原文拆出的日志条。');
    }),
    Coverage('日报汇总', '同上', (c) async {
      _expectShown('这一天还没有日志，也就还没有从原文拆出的日志条。');
    }),
    Coverage('导出功能', '同上', (c) async {
      _expectShown('这一天还没有日志，也就还没有从原文拆出的日志条。');
    }),
    _flipCoverage(),
  ]);

  // 日志本身没取到：正文整块换成「重试」，日期条与翻转照旧。
  final journalFail = _page(
    '日志页 · 日志取数失败',
    () => const FieldJournalPage(),
    api: () => _failsOnce('GET', '/api/journals', 500, '取日志时服务端出错',
        journalJson()['data']),
  );
  coverScreen(journalFail, <Coverage>[
    ..._journalDateBar(_today, hasJournal: false),
    Coverage('重试', '把这一天的日志重新取一次，取到了就照常呈现', (c) async {
      _expectShown('日志原文');
      _expectGone('取日志时服务端出错');
      expect(c.api.count('GET', '/api/journals'), 2);
    }),
    _flipCoverage(),
  ]);

  // 任务清单没取到：正文在，与我相关的任务整块换成「重试」。
  final tasksFail = _page(
    '日志页 · 任务取数失败',
    () => const FieldJournalPage(),
    api: () => _failsOnce('GET', '/api/journals/tasks', 500, '取任务时服务端出错',
        allTasksJson()['data']),
  );
  coverScreen(tasksFail, <Coverage>[
    ..._journalDateBar(_today),
    _journalBodyEdit(),
    Coverage('重试', '把相关任务重新取一次，取到了就列出来', (c) async {
      // 名字「容器镜像归属改造」此刻在页面上有两处（引用任务的卡片、任务行），
      // 故按只在任务行上出现的那句摘要断言。
      _expectShown('3 项');
      _expectShown('本页日志拆出 ×2');
      _expectGone('取任务时服务端出错');
      expect(c.api.count('GET', '/api/journals/tasks'), 2);
    }),
    Coverage(_flipId(), '翻到任务面：任务没取到，那一面照实报错并给一颗重试',
        (c) async {
      _expectShown('我的任务');
      _expectShown('0 项');
      _expectShown('取任务时服务端出错');
    }),
  ]);
}

/// 右下角那颗翻转控件（↔）。它只有图标、没有 tooltip，标识由图标名给出。
String _flipId() => 'icon:swap_horiz';

/// 翻面那一条：两句话说的是同一颗按钮，只是点它的时候在哪一面上。
Coverage _flipCoverage({bool back = false}) => Coverage(
      _flipId(),
      back ? '翻回日志面' : '翻到任务面（一个入口两个面，靠这颗翻转）',
      (c) async {
        if (back) {
          _expectShown('日志原文');
          _expectGone('我的任务');
        } else {
          _expectShown('我的任务');
          _expectShown('3 项');
          _expectShown('导出功能');
          _expectGone('日志原文');
        }
      },
    );

// ── 日志编辑器与引用任务弹层 ──────────────────────────────────────

void _editorScreens() {
  final write = Screen(nested: _noNested,
    id: '写日志编辑器',
    api: () => FakeApi(fallback: fieldHandler(journal: noJournalJson())),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, '写日志');
    },
  );
  coverScreen(write, <Coverage>[
    Coverage('Back', '不写就退出去：一个字都不上送，回到日志页原来的那一态'
        '（这一屏是「这一天还没写」，故回来看到的还是那张空卡）', (c) async {
      _expectShown('${dateText(_today)} 还没有日志');
      _expectGone('写这一天的日志');
      expect(c.api.count('POST', '/api/journals'), 0);
    }),
    Coverage('选择任务', '打开引用任务的选择器：一项都没选，可选项是全部相关任务',
        (c) async {
      _expectShown('引用任务');
      _expectShown('已选 0 项');
      _expectShown('容器镜像归属改造');
      expect(_pickerTile(c.tester, '容器镜像归属改造').value, isFalse);
    }),
    Coverage('保存', '把这一天的原文与引用的任务一起 POST 出去；服务端存下来即返回，'
        '页面随之退回日志页（假服务端这条路径上永远回「没写过」，故回来后仍是空卡 ——'
        '假服务端按日期分不出这一条，不是界面没刷新）', (c) async {
      final call = c.api.lastCall('POST', '/api/journals');
      expect(call, isNotNull, reason: '没发出保存请求');
      expect(call!['logDate'], dateText(_today));
      expect(call['taskIds'], isEmpty);
      _expectShown('${dateText(_today)} 还没有日志');
      _expectGone('写这一天的日志');
    }),
  ]);

  final picker = Screen(nested: _noNested,
    id: '写日志编辑器 · 引用任务弹层',
    api: () => FakeApi(fallback: fieldHandler(journal: noJournalJson())),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, '写日志');
      await _tapId(tester, '选择任务');
    },
  );
  coverScreen(picker, <Coverage>[
    Coverage('容器镜像归属改造', '勾上这一项，已选计数跟着走', (c) async {
      expect(_pickerTile(c.tester, '容器镜像归属改造').value, isTrue);
      _expectShown('已选 1 项');
    }),
    Coverage('日报汇总', '勾上这一项', (c) async {
      expect(_pickerTile(c.tester, '日报汇总').value, isTrue);
      _expectShown('已选 1 项');
    }),
    Coverage('导出功能', '勾上这一项', (c) async {
      expect(_pickerTile(c.tester, '导出功能').value, isTrue);
      _expectShown('已选 1 项');
    }),
    Coverage('完成', '什么都没勾就完成：编辑器那边仍然是没有引用任何任务',
        (c) async {
      _expectNoSheet(c.tester);
      _expectShown('还没有引用任何任务。');
    }),
  ]);

  final edit = Screen(nested: _noNested,
    id: '编辑日志 · 已有日志',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, '编辑这一天的日志~2');
    },
  );
  coverScreen(edit, <Coverage>[
    Coverage('Back', '不改就退出去：一个字都不上送', (c) async {
      _expectShown('日志原文');
      expect(c.api.count('POST', '/api/journals'), 0);
    }),
    Coverage('选择任务', '打开选择器时，这一天已引用的那一项是勾上的', (c) async {
      _expectShown('已选 1 项');
      expect(_pickerTile(c.tester, '容器镜像归属改造').value, isTrue);
    }),
    Coverage('容器镜像归属改造', '标签上的叉：把它从引用里去掉。'
        '叉本身不单列一条（它在标签的可点区里，枚举规则把可点祖先之下的控件算作'
        '那一行的内部实现）；而标签的正中没有 onPressed，点了不反应 —— '
        '故这一条点名点它里面的那颗图标', (c) async {
      await _tapChipDelete(c.tester, '容器镜像归属改造');
      _expectShown('还没有引用任何任务。');
      _expectGone('容器镜像归属改造');
    }),
    Coverage('保存', '更新这一天的日志（每人每天至多一条，保存即更新它）',
        (c) async {
      final call = c.api.lastCall('POST', '/api/journals');
      expect(call, isNotNull, reason: '没发出保存请求');
      expect(call!['logDate'], dateText(_today));
      expect(call['taskIds'], <Object?>[1]);
      expect(call['contentToday'], '重构了容器镜像归属的取数路径。');
      _expectShown('日志原文');
    }),
  ]);

  final history = Screen(nested: _noNested,
    id: '历史日志页',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldJournalPage());
      await _tapId(tester, '历史日志');
    },
  );
  coverScreen(history, <Coverage>[
    Coverage('Back', '退出历史日志，回到原来那一天', (c) async {
      _expectShown('日志原文');
      _expectShown(_dateLine(_today));
    }),
    for (var i = 1; i <= 3; i++)
      Coverage(_dateLine(DateTime(_today.year, _today.month, _today.day - i)),
          '选中这一天，回到日志页时就是那一天（不在今天了，故多出「回到今天」）',
          (c) async {
        final date = DateTime(_today.year, _today.month, _today.day - i);
        _expectShown(_dateLine(date));
        _expectTip('回到今天');
      }),
  ]);
}

// ── AI 分析页 ────────────────────────────────────────────────────

void _aiScreens() {
  final page = _page('AI 分析页', () => const FieldAiPage());
  coverScreen(page, <Coverage>[
    Coverage('重新取一次', '把已有报告与客观数据重新取一次', (c) async {
      expect(c.api.count('GET', '/api/ai/insight'), 2);
      _expectShown('客观数据');
    }),
    Coverage('重新分析', '请服务端重跑一次分析，拿回来的还是这份报告',
        (c) async {
      expect(c.api.count('POST', '/api/ai/analyze'), 1);
      _expectShown('画像');
      _expectGone('分析未完成');
    }),
  ]);

  // 部署目标上的实情：AI 密钥尚未生效，重新分析会拿到 502。这里断言的是
  // 「服务端拒绝时客户端如实报错」，不是断言分析成功。
  final rejected = _page(
    'AI 分析页 · 重新分析被拒',
    () => const FieldAiPage(),
    api: () => FakeApi(fallback: fieldHandler())
      ..on('POST', '/api/ai/analyze', (_) => aiAnalyzeUnavailable()),
  );
  coverScreen(rejected, <Coverage>[
    Coverage('重新取一次', '把服务端那份报告重新取一次：失败横幅由这一次的结果决定，'
        '取到了就照常呈现', (c) async {
      expect(c.api.count('GET', '/api/ai/insight'), 2);
      _expectShown('客观数据');
    }),
    Coverage('重新分析', '服务端 502 时把服务端那句话原样摆出来，不兜底、'
        '也不把上一次的报告换成一份假的', (c) async {
      _expectShown('分析未完成');
      _expectShown('分析未完成：模型服务不可用（AI 凭据未在部署目标生效）');
      // 上一次取到的那份报告还在原地
      _expectShown('画像');
    }),
  ]);

  final fail = _page(
    'AI 分析页 · 取数失败',
    () => const FieldAiPage(),
    api: () => _failsOnce('GET', '/api/ai/insight', 500, '取分析时服务端出错',
        insightJson()['data']),
  );
  coverScreen(fail, <Coverage>[
    Coverage('重新取一次', '失败态下 AppBar 那颗也点得动：静默重取一次，'
        '取到了就照常呈现', (c) async {
      _expectShown('客观数据');
      _expectGone('取分析时服务端出错');
      expect(c.api.count('GET', '/api/ai/insight'), 2);
    }),
    Coverage('重试', '同样是把报告重新取一次，取到了就照常呈现', (c) async {
      _expectShown('客观数据');
      _expectGone('取分析时服务端出错');
      expect(c.api.count('GET', '/api/ai/insight'), 2);
    }),
  ]);
}

// ── 我的 ─────────────────────────────────────────────────────────

void _profileScreens() {
  final page = _page('我的', () => const FieldProfilePage());
  coverScreen(page, <Coverage>[
    Coverage('刷新', '资料与统计都重新取一次（统计不得是过期数值）', (c) async {
      expect(c.api.count('GET', '/api/profile'), 2);
      expect(c.api.count('GET', '/api/profile/stats'), 2);
    }),
    Coverage('修改个人信息', '进编辑页，且当前资料回填进去', (c) async {
      _expectShown('修改个人信息');
      expect(_fieldText(c.tester, '姓名'), '张三');
    }),
  ]);

  final edit = Screen(nested: _noNested,
    id: '我的 · 编辑资料',
    api: () => FakeApi(fallback: fieldHandler()),
    open: (tester, session) async {
      await _pump(tester, session, const FieldProfilePage());
      await _tapId(tester, '修改个人信息');
    },
  );
  coverScreen(edit, <Coverage>[
    Coverage('Back', '不改就退出去：不发请求，姓名还是原来那个', (c) async {
      _expectShown('张三');
      expect(c.api.count('PUT', '/api/profile'), 0);
    }),
    Coverage('保存', '把填的资料 PUT 上去，服务端存下来即返回，页面随之退回「我的」'
        '（「我的」自己也有一颗「修改个人信息」，故不能拿它当「退回来了」的证据；'
        '按编辑页那颗「保存」没了、以及列表里换成了服务端存下的名字来断）',
        (c) async {
      final call = c.api.lastCall('PUT', '/api/profile');
      expect(call, isNotNull, reason: '没发出保存请求');
      expect(call!['name'], '张三');
      expect(call['age'], 30);
      expect(call['mbti'], 'INTJ');
      _expectShown('张三丰');
      _expectShown('统计');
      _expectGone('保存');
    }),
  ]);

  final fail = _page(
    '我的 · 取数失败',
    () => const FieldProfilePage(),
    api: () => _failsOnce('GET', '/api/profile', 500, '取资料时服务端出错',
        profileJson('张三')['data']),
  );
  coverScreen(fail, <Coverage>[
    Coverage('刷新', '失败态下那颗也点得动：重新取资料（顺带把统计也重取）', (c) async {
      _expectShown('修改个人信息');
      _expectShown('张三');
      _expectGone('取资料时服务端出错');
      expect(c.api.count('GET', '/api/profile'), 2);
    }),
    Coverage('重试', '把资料重新取一次，取到了就照常呈现', (c) async {
      _expectShown('修改个人信息');
      _expectShown('张三');
      _expectGone('取资料时服务端出错');
      expect(c.api.count('GET', '/api/profile'), 2);
    }),
  ]);
}

String _two(int value) => value < 10 ? '0$value' : '$value';
