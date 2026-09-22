/// 这套用例要回答的问题只有一个：**页面上每一个可点的东西，都被人点过、
/// 并且点下去的效果被核对过**。
///
/// 它防的是「后来新加了一个按钮，没人管它」—— 所以机制是**先枚举、再比对
/// 登记表**：页面上有、登记表里没有的控件会让测试变红。反过来，登记表里写了
/// 而页面上找不到的（改名、删掉、挪走）同样变红。
///
/// 下面三处口径是本文件最该看的地方，因为它们决定了这套用例能兜住什么、
/// 兜不住什么。
///
/// ## 一、「可点控件」的判据
///
/// Flutter 没有一个「按钮」基类可查：`ButtonStyleButton` 只覆盖
/// Filled/Text/Outlined/Elevated 四种，`IconButton`、`InkWell`、`ListTile`、
/// `NavigationBar` 的目的地都不继承它（`IconButton` 内部**包着**一个
/// ButtonStyleButton，`ListTile` 内部**包着**一个 InkWell）。所以判据是一张
/// 类型清单 [isTappable]，逐条对着本工程的用法写：
///
/// - 按钮类：`ButtonStyleButton`、`IconButton`、`FloatingActionButton`
/// - 行/卡片类：`InkWell`/`InkResponse`、`ListTile`、`CheckboxListTile`
/// - 下拉与开关：`DropdownButton`（`DropdownButtonFormField` 里就是它）、
///   `FilterChip` 等各类 Chip
/// - 结构性可点：`ExpansionTile`（点标题展开/收起）、`NavigationDestination`
///
/// 两条**刻意不列**的东西，以及理由：
///
/// - **`GestureDetector`**。它没有视觉形态（无水波纹、无默认尺寸），本工程
///   的业务控件没有一个是靠它做的；而 `Tooltip` 内部恰恰用它来接「点一下
///   把气泡弹出来」—— 绿墙上有 365 个 Tooltip 格子，把它们算成 365 个控件
///   只会把登记表淹掉。故不分。
/// - **`TextField`/`TextFormField`**。它们是输入控件，不是可点控件；「点一下」
///   对它们没有独立语义（点进去是为了打字）。它们的录入行为由
///   test/field_pages_test.dart 的行为用例覆盖。
///
/// 另外两条去重与可见性规则：
///
/// - **只认最外层可点的那个**。`ListTile` 里的 InkWell、`TextButton` 里的
///   InkWell、`IconButton` 里的 ButtonStyleButton、`InputChip` 里的删除图标，
///   都是同一块可点区域的内部实现，故「有可点祖先的子控件不计」。
/// - **盖住的、看不见的不算**。「可点」按用户此刻能不能点到算：中心点做一次
///   命中测试，命中链里没有自己就说明点不到 —— 被对话框的遮罩盖住的下层页面、
///   `IndexedStack` 里没被选中的那一面（日志页的任务面就是这样）都在此列。
///   这些界面对应的控件在「先把界面打开到那一步」的另一个登记块里覆盖。
///
/// ## 二、控件的稳定标识
///
/// 页面里没有 `Key`，可用 `Key` 的也就日历那几个格子），所以标识只能从看得见
/// 的东西推。按这个顺序取，取到就停：
///
/// 1. `IconButton` 的 tooltip —— 图标按钮只有图标，tooltip 才是它的名字；
/// 2. 下拉框**此刻显示的那一项**。不能退到第 3 条：`DropdownButton` 把全部
///    候选项都摊在树里、只让选中那个可见，取「第一个文本」会一律取到第一个
///    候选项，三个筛选框全同名；
/// 3. 子树里第一个非空文本 —— 按钮的标题、列表项的首行；
/// 4. 都没有（只有图标的小方块，如表单里的日期/清除）：取最近一层祖先文本当
///    上下文，再挂上图标名。这一层特意先看 `InputDecorator.decoration.labelText`
///    ——表单里两个同类小方块，子树里的第一个文本往往都是「未设置」，靠它才
///    分得开；
/// 5. 实在没辙才落到控件类型名（`<InkWell>` 这样），此时登记表上会一眼看出
///    来 —— 这是刻意留的难看样子。
///
/// 同一界面上若有多个同名的（表格里每行一个「变更」），按在树里的先后加
/// `~1`、`~2`。
///
/// 这套标识有一个刻意的副作用：**改文案、挪位置会让测试变红**。这是要的 ——
/// 文案与位置正是「这是哪个控件」的唯一线索，换了就该有人重新核一遍。
///
/// ## 三、每个控件都在干净初态下点按
///
/// 一条登记项 = 一次完整的「开界面 → 点 → 核对」。开界面时整棵树重挂
/// （见 [pumpPage]），上一轮 push 出去的页面、弹出的对话框、挂着的计时器
/// 全随之消失。所以顺序无关、互相不串味，也不需要在用例里手工 pop 回去。
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/session/session.dart';

import 'fake_api.dart';

// ── 一、可点控件的判据 ────────────────────────────────────────────

/// 这个 widget 自己可不可点（不管它是不是被别的可点控件包着）。
bool isTappable(Widget widget) {
  if (widget is ButtonStyleButton) {
    return widget.onPressed != null || widget.onLongPress != null;
  }
  if (widget is IconButton) return widget.onPressed != null;
  if (widget is FloatingActionButton) return widget.onPressed != null;
  if (widget is ListTile) {
    return widget.onTap != null || widget.onLongPress != null;
  }
  if (widget is CheckboxListTile) return widget.onChanged != null;
  if (widget is SwitchListTile) return widget.onChanged != null;
  if (widget is DropdownButton) return _dropdownEnabled(widget);
  if (widget is ExpansionTile) return true;
  if (widget is NavigationDestination) return true;
  if (widget is FilterChip) return widget.onSelected != null;
  if (widget is ChoiceChip) return widget.onSelected != null;
  if (widget is ActionChip) return widget.onPressed != null;
  if (widget is InputChip) {
    return widget.onPressed != null ||
        widget.onSelected != null ||
        widget.onDeleted != null;
  }
  if (widget is Chip) return widget.onDeleted != null;
  if (widget is InkWell) return widget.onTap != null || widget.onLongPress != null;
  if (widget is InkResponse) {
    return widget.onTap != null || widget.onLongPress != null;
  }
  return false;
}

/// 枚举出来的一个控件。
class FoundControl {
  FoundControl({
    required this.id,
    required this.label,
    required this.element,
  }) : typeName = element.widget.runtimeType.toString();

  /// 稳定标识，形如 `日志页/编辑这一天的日志`、`人员管理/变更~2`。
  final String id;

  /// 人话：这个控件长什么样。
  final String label;

  final Element element;

  /// 控件类型名。**在枚举时就记下来**：枚举之后整棵树会被拆掉重挂
  /// （见 [resetTree]），那时 element 已经死了，`element.widget` 会直接抛。
  final String typeName;

  /// 恰好指向这一个元素的 Finder —— 同名控件不止一个时也不会点错人。
  Finder get finder => find.byElementPredicate(
        (node) => identical(node, element),
        description: id,
      );

  @override
  String toString() => '$id（$typeName）';
}

/// 当前最上面那条路由 —— 枚举只数它，不数被它盖住的下层页面。
bool onTopRoute(Element element) {
  final route = ModalRoute.of(element);
  return route == null || route.isCurrent;
}

/// 枚举一个界面此刻**能点到**的全部控件。
///
/// [requireFits] 打开时（默认），若界面上还有没滚出来的内容就直接失败：
/// 那部分控件枚举不到，会悄悄漏出登记表 —— 与其漏掉，不如报错让人把视口
/// 调大、或把这个界面拆成两块。见 [_expectFitsViewport]。
Map<String, FoundControl> enumerateControls(
  WidgetTester tester, {
  bool requireFits = true,
}) {
  if (requireFits) expectFitsViewport(tester);

  // 先收候选：可点、在最上层、且没有可点的祖先。
  final candidates = <Element>[];
  for (final element in tester.allElements) {
    if (!isTappable(element.widget)) continue;
    if (!onTopRoute(element)) continue;
    if (_hasTappableAncestor(element)) continue;
    if (!_hitTestable(tester, element)) continue;
    candidates.add(element);
  }

  // 再定标识：同名按树里的先后编号。
  final labels = <String>[];
  final controls = <FoundControl>[];
  final counts = <String, int>{};
  for (final element in candidates) {
    final label = labelOf(element);
    labels.add(label);
    counts[label] = (counts[label] ?? 0) + 1;
  }
  final seen = <String, int>{};
  for (var i = 0; i < candidates.length; i++) {
    final label = labels[i];
    final total = counts[label]!;
    final index = (seen[label] = (seen[label] ?? 0) + 1);
    final id = total > 1 ? '$label~$index' : label;
    controls.add(
      FoundControl(id: id, label: label, element: candidates[i]),
    );
  }

  final byId = <String, FoundControl>{};
  for (final control in controls) {
    byId[control.id] = control;
  }
  return byId;
}

/// 界面上还有没露出来的内容时失败。
///
/// 枚举看不到视口外的东西，所以「整屏放得下」是枚举完整的前提条件。三种
/// 情况各有各的说法：
///
/// - **纵向滚动且滚得动**：一定有控件藏在视口外，直接失败。
/// - **横向滚动且滚得动**：只有当它里面真的摆着可点控件时才算问题。个人页
///   那条绿墙横着滚是**刻意的**（一年 53 列，一屏放不下），它一格控件都没有
///   （格子只是 Tooltip），不该因此报错；人员管理那张表横着滚则是真问题 ——
///   操作列会被推出视口，那些按钮就漏出登记表了。
/// - **不在当前这一面的**：`IndexedStack` 里没被选中的那几页、被对话框盖住的
///   下层，枚举本来就不数它们，这里也不数。
/// - **分页器**：`TabBarView`/`PageView` 就是一屏一页地翻，「还有一屏没露出来」
///   是它的本分而不是毛病 —— 它的 `maxScrollExtent` 恰好等于一屏宽，永远命中
///   下面那条横向规则。页签翻到另一面之后的控件由「那个页签」自己的登记块覆盖
///   （见组织架构页的部门/团队两个界面），不必在这里报错。
void expectFitsViewport(WidgetTester tester) {
  final offenders = <String>[];
  for (final element in tester.allElements) {
    if (element.widget is! Scrollable) continue;
    if (!onTopRoute(element)) continue;
    if (!Visibility.of(element)) continue;
    if (element is! StatefulElement) continue;
    if (_insidePager(element)) continue;
    final state = element.state;
    if (state is! ScrollableState) continue;
    try {
      final position = state.position;
      if (position.maxScrollExtent <= 0.5) continue;
      final vertical =
          axisDirectionToAxis(position.axisDirection) == Axis.vertical;
      if (!vertical && !_containsTappable(element)) continue;
      offenders.add(
        '${vertical ? '纵向' : '横向'}还有 '
        '${position.maxScrollExtent.toStringAsFixed(0)}px 没露出来'
        '${vertical ? '' : '（里面有可点控件）'}',
      );
    } catch (_) {
      // 位置还没挂上（正在重建）—— 下一帧再看，此处不算问题。
    }
  }
  if (offenders.isEmpty) return;
  fail(
    '这个界面在测试视口里放不下，枚举会漏掉视口外的控件：\n'
    '  ${offenders.take(3).join('\n  ')}\n'
    '把该界面的视口调大（见 test/button_coverage_*_test.dart 各 Screen），'
    '或把界面拆小块 —— 不要就这么放过去。',
  );
}

/// 这个滚动区是不是某个分页器（`PageView`/`TabBarView`）的内部实现。
bool _insidePager(Element element) {
  var inside = false;
  element.visitAncestorElements((node) {
    if (node.widget is PageView) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

/// 子树里有没有可点控件。
bool _containsTappable(Element root) {
  var found = false;
  void visit(Element node) {
    if (found) return;
    if (isTappable(node.widget)) {
      found = true;
      return;
    }
    node.visitChildren(visit);
  }

  root.visitChildren(visit);
  return found;
}

/// 顶层路由上、且当前这一面看得见的某个文本。
///
/// 两层过滤都是必须的。点开新页面之后，下层页面的字仍在树里（被不透明路由
/// 盖住而已），故要有路由这一层；而员工端外壳把五页并排放在 `IndexedStack`
/// 里保活，五页的字**同时**在树上、只有一页可见，故还要有可见性这一层 ——
/// 否则「切到日志页」会断言成「主页的字还在」，压根验不出切换。
Finder textOnTop(String text) => find.byElementPredicate(
      (node) => node.widget is Text &&
          (node.widget as Text).data == text &&
          onTopRoute(node) &&
          Visibility.of(node),
      description: '顶层路由上的「$text」',
    );

/// 顶层路由上、且当前这一面看得见的某个 tooltip。
///
/// 同一个按钮，**认它**与**断言它出现了**走的是两条路：`IconButton` 的
/// [labelOf] 读 `IconButton.tooltip`（所以登记表里写的是「上个月」这样的名字），
/// 而页面上并没有这个 `Text` —— tooltip 是长按才浮出来的 `Tooltip` widget。
/// 断言「点了翻月之后标题变成了上个月」就得按 tooltip 找，不能按 [textOnTop]。
Finder tooltipOnTop(String message) => find.byElementPredicate(
      (node) => node.widget is Tooltip &&
          (node.widget as Tooltip).message == message &&
          onTopRoute(node) &&
          Visibility.of(node),
      description: '顶层路由上的「$message」提示',
    );

/// 顶层路由上、且当前这一面看得见的全部文本。
///
/// 只给诊断用：界面停在错误态、弹窗里没有候选项这类毛病，光看控件清单
/// 看不出所以然，把页面上的字一起打出来，一眼就知道停在哪一态。
List<String> visibleTexts(WidgetTester tester) => tester.allElements
    .where((node) => node.widget is Text && onTopRoute(node) && Visibility.of(node))
    .map((node) => (node.widget as Text).data)
    .whereType<String>()
    .where((text) => text.trim().isNotEmpty)
    .toList();

/// 控件在树里的第一个非空文本 —— 按钮的标题、列表项的首行、下拉框的标签。
String? firstText(Element element) {
  String? found;
  void visit(Element node) {
    if (found != null) return;
    final widget = node.widget;
    if (widget is Text && (widget.data?.trim().isNotEmpty ?? false)) {
      found = widget.data!.trim();
      return;
    }
    node.visitChildren(visit);
  }

  element.visitChildren(visit);
  return found;
}

/// 控件的稳定标识（见文件头「二」）。
String labelOf(Element element) {
  final widget = element.widget;
  if (widget is IconButton && (widget.tooltip?.trim().isNotEmpty ?? false)) {
    return widget.tooltip!.trim();
  }
  // 下拉框：显示在框里的就是选中项（没选就是提示语）。不能走「第一个文本」
  // 那条路 —— `DropdownButton` 把全部候选项都摊在树里、只让选中那个可见，
  // 取第一个只会一律取到第一个候选项。
  if (widget is DropdownButton) {
    final shown = _dropdownShownText(widget);
    if (shown != null) return _squeeze(shown);
  }
  final own = firstText(element);
  if (own != null) return _squeeze(own);

  // 只有图标的控件（表单里的日期/清除这样的小方块）：拿最近的祖先文本
  // 补一句上下文，再挂上图标名 —— 光一个图标名说不清是哪个。
  final context = _nearestAncestorText(element);
  final icon = _iconName(element);
  if (context != null && icon != null) return '${_squeeze(context)}·$icon';
  if (context != null) return _squeeze(context);
  if (icon != null) return icon;
  return '<${widget.runtimeType}>';
}

/// 下拉框此刻可不可选（`onChanged` 为空就是禁用的）。
///
/// 这一读必须走 `dynamic`：手里的静态类型是 `DropdownButton<dynamic>`，而实际
/// 对象是 `DropdownButton<String>`，它的 `onChanged` 是 `void Function(String?)?`。
/// 泛型的**函数类型字段**在协变读取时 Dart 会插一次运行时检查，
/// `void Function(String?)` 过不了 `void Function(dynamic)` 那一关，直接抛
/// `_TypeError`（列表字段不会有这个问题 —— 函数参数是逆变的，列表不是）。
bool _dropdownEnabled(DropdownButton<dynamic> button) =>
    (button as dynamic).onChanged != null;

/// 下拉框此刻显示着什么。没选中任何一项时返回 null（退回通用取法）。
String? _dropdownShownText(DropdownButton<dynamic> button) {
  String? textOf(Widget? widget) {
    if (widget is Text) {
      final data = widget.data?.trim();
      if (data != null && data.isNotEmpty) return data;
    }
    return null;
  }

  final value = button.value;
  if (value == null) return textOf(button.hint) ?? '未选择';
  for (final item in button.items ?? const <DropdownMenuItem<dynamic>>[]) {
    if (item.value == value) return textOf(item.child);
  }
  return null;
}

/// 最近的有文本的祖先，只给「连图标带上下文」那条标识用。[element] 自己
/// 子树里的字不算 —— 那是它自己的值（时间小方块里的「未设置」）。
///
/// 分两趟走，且**先**趟走到底：
///
/// 1. 整个祖先链上找最近的 `InputDecorator` 标签。表单里两个同类小方块
///    （开始时间 / 截止时间的日期图标）子树里的第一个文本都是「未设置」，
///    只有标签能把它们分开。若边走边取「第一个有字的祖先」，那么第一趟
///    还没走到输入框，就会被中间那层 `Row` 的「未设置」截住 —— 两个控件
///    于是同名。
/// 2. 找不到标签才退回「最近的祖先文本」。
String? _nearestAncestorText(Element element) {
  String? label;
  var depth = 0;
  element.visitAncestorElements((node) {
    if (++depth > 8) return false;
    final widget = node.widget;
    if (widget is InputDecorator) {
      final text = widget.decoration.labelText?.trim();
      if (text != null && text.isNotEmpty) {
        label = text;
        return false;
      }
    }
    return true;
  });
  if (label != null) return label;

  String? found;
  depth = 0;
  element.visitAncestorElements((node) {
    if (++depth > 4) return false;
    final text = firstText(node);
    if (text != null) {
      found = text;
      return false;
    }
    return true;
  });
  return found;
}

/// 子树里第一个图标的可读名，如 `icon:event`。
String? _iconName(Element element) {
  String? found;
  void visit(Element node) {
    if (found != null) return;
    final widget = node.widget;
    if (widget is Icon) {
      final icon = widget.icon;
      found = 'icon:${_glyphNames[icon] ?? icon?.codePoint.toRadixString(16)}';
      return;
    }
    node.visitChildren(visit);
  }

  element.visitChildren(visit);
  return found;
}

/// 只给「没有文本的控件」兜底用的少数几个图标 —— 用到才加，不做全量映射。
///
/// 键直接用 `Icons` 常量（`IconData` 自带 `==`，不必去抄码点）：
/// 日志页右下角那个翻转控件只有图标、没有 tooltip，文档里写作「↔」，
/// 实现用的是 `Icons.swap_horiz`；任务表单里那对日期/清除小方块同理。
final Map<IconData, String> _glyphNames = {
  Icons.swap_horiz: 'swap_horiz',
  Icons.event: 'event',
  Icons.close: 'close',
  Icons.arrow_back: 'arrow_back',
};

String _squeeze(String text) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return flat.length <= 24 ? flat : '${flat.substring(0, 23)}…';
}

/// 有没有可点的**祖先**（有的话它就是某个大控件的内部实现，不单独算一个）。
///
/// `ExpansionTile` 是唯一的例外，而且这个例外要分两半说：
///
/// - 它内部那个表头 `ListTile` 是它自己建的，点它和点 `ExpansionTile` 是同一件事
///   （都只切换展开/收起），**算同一个控件** —— 候选不是 `ExpansionTile` 自己，
///   就说明身在表头里，到此为止。
/// - 它 `children` 里的东西不在它的命中范围里，各算各的。组织架构那棵树正是一层
///   套一层 ——「公司」里套着「研发部」、再套着「平台组」—— 若把 `ExpansionTile`
///   当祖先一票否决，三层只会剩下最外面那一个，里面两层的展开/收起就漏出登记表了。
///   故候选自己也是 `ExpansionTile` 时继续往上找，不停。
bool _hasTappableAncestor(Element element) {
  final inner = element.widget is ExpansionTile;
  var found = false;
  element.visitAncestorElements((node) {
    final widget = node.widget;
    if (widget is ExpansionTile) {
      if (inner) return true;
      found = true;
      return false;
    }
    if (isTappable(widget)) {
      found = true;
      return false;
    }
    return true;
  });
  return found;
}

/// 控件此刻点得到吗 —— 取它的中心做一次命中测试，看命中链里有没有它。
///
/// 被对话框遮罩盖住、在 `IndexedStack` 里没被选中、滚出了视口，都会在这里
/// 判为点不到。
bool _hitTestable(WidgetTester tester, Element element) {
  final object = element.renderObject;
  if (object is! RenderBox || !object.hasSize || object.size.isEmpty) {
    return false;
  }
  final Offset center = object.localToGlobal(object.size.center(Offset.zero));
  final HitTestResult result;
  try {
    result = tester.hitTestOnBinding(center);
  } catch (_) {
    return false;
  }
  for (final entry in result.path) {
    final target = entry.target;
    if (target is! RenderObject) continue;
    RenderObject? node = target;
    while (node != null) {
      if (identical(node, object)) return true;
      node = node.parent;
    }
  }
  return false;
}

/// 页面上的**嵌套控件**：本身可点，却整个嵌在另一个可点控件里，故
/// [enumerateControls] 不单列它们（理由见 [_hasTappableAncestor]）。
///
/// 这是覆盖测试唯一的暗角 —— 它既不在控件清单里（登记表比对管不到），也不会
/// 被点按阶段点到。故要求把每个嵌套控件**点名记在 `Screen.nested` 里**，并写明
/// 它由哪一条登记顺手点掉；[coverScreen] 会拿这里列出来的东西去核对那张册子。
///
/// 判据只认「藏在大面积可点区里的另一颗按钮」，三条排除规则都是为了滤掉噪音：
///
/// - **外面那层本身就是一颗按钮**（`ButtonStyleButton`、`IconButton`、`FloatingActionButton`、
///   各种 chip）：它内部必然还有一层 `InkWell`/`ButtonStyleButton`（M3 的
///   `IconButton` 就是 `ButtonStyleButton`），那是它自己的机件，不是另一颗按钮。
/// - **与外面那层同名**：`ListTile` 自建的 `InkWell` 与它取到的是同一段文字，
///   点哪层都是同一件事。`ExpansionTile` 自建的表头同理。
/// - **`ExpansionTile` 本身**：层层相套的树里，里面那层是真控件（登记表管得到它），
///   不是藏着的东西。
///
/// 剩下的才真是「藏起来的按钮」：任务行里的「打开任务详情」、主页任务行里日志条
/// 取不到时那颗「重试」。
List<String> nestedControls(WidgetTester tester) {
  final labels = <String>{};
  for (final element in tester.allElements) {
    if (!isTappable(element.widget)) continue;
    if (!onTopRoute(element)) continue;
    if (!Visibility.of(element)) continue;
    if (!_hasTappableAncestor(element)) continue;
    if (!_hitTestable(tester, element)) continue;
    if (element.widget is ExpansionTile) continue;
    Element? nearest;
    element.visitAncestorElements((node) {
      if (isTappable(node.widget)) {
        nearest = node;
        return false;
      }
      return true;
    });
    final host = nearest;
    if (host == null) continue;
    if (!_isRegionHost(host.widget)) continue;
    if (labelOf(element) == labelOf(host)) continue;
    labels.add(labelOf(element));
  }
  return labels.toList()..sort();
}

/// 外面那层是「一片可点的区域」而不是一颗按钮 —— 只有区域里才谈得上藏按钮。
bool _isRegionHost(Widget widget) =>
    widget is ListTile ||
    widget is InkWell ||
    widget is InkResponse ||
    widget is ExpansionTile;

/// 推帧直到没有待推的帧，但**封顶** —— 给「永远等不到安静」的界面用。
/// 员工端外壳把五页保活在同一个 `IndexedStack` 里，而其中三页的取数要等自己
/// 被选中才开始（`didChangeDependencies` 里问 `Visibility.of`）。于是没被选中
/// 的那几页停在加载态，转圈动画一直在转（`Visibility.maintain` 不关它们的
/// ticker），`pumpAndSettle` 永远等不到头。这类界面上只能有界推帧：先推
/// [minFrames] 帧把微任务里的假 HTTP 应答放过去，之后只要没有待推的帧就收工。
/// 能安定的界面因此与 `pumpAndSettle` 等价，安不了的也在 [maxFrames] 帧后停下
/// （默认 60 帧 × 50ms = 3 秒假时间，够走完一次取数 + 一次页面切换）。
Future<void> settleOrCap(
  WidgetTester tester, {
  int minFrames = 4,
  int maxFrames = 60,
  Duration step = const Duration(milliseconds: 50),
}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(step);
    if (i + 1 >= minFrames && !tester.binding.hasScheduledFrame) return;
  }
}

/// 把一个控件点到：先确保它露出来，再点到它的中心。
///
/// [settle] 为 false 时改用 [settleOrCap] —— 只给「点了之后落进员工端外壳」
/// 这类界面用（见 [Screen.settles]）。
Future<void> tapControl(
  WidgetTester tester,
  FoundControl control, {
  bool settle = true,
}) async {
  Future<void> after() async {
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await settleOrCap(tester);
    }
  }

  try {
    await tester.ensureVisible(control.finder);
    await after();
  } catch (_) {
    // 不在滚动区里 —— 本来就露着，直接点。
  }
  await tester.tap(_tapTarget(control));
  await after();
}

/// 点这个控件的哪个位置。
///
/// `ExpansionTile` 要单说：它的 render box 把自己加上整棵展开出来的子树一起框住，
/// 点它的中心会落到某个**子节点**上 —— 组织树一层套一层，点「公司」的中心，
/// 实际点中的是「平台组」。它真正的命中区只有内部那一行表头，故改点表头
/// （表头是 `ExpansionTile` 内部建的 `ListTile`，在子树的先序里排第一个）。
Finder _tapTarget(FoundControl control) {
  if (control.element.widget is ExpansionTile) {
    return find
        .descendant(of: control.finder, matching: find.byType(ListTile))
        .first;
  }
  return control.finder;
}

// ── 二、登记表与驱动 ──────────────────────────────────────────────

/// 一次点按之后能拿到的东西：测试器、这台假服务端、以及这个会话。
class TapContext {
  TapContext(this.tester, this.api, this.session);

  final WidgetTester tester;
  final FakeApi api;
  final Session session;
}

/// 一个界面：一台新假服务端 + 一套「从空树走到这个界面」的开场动作。
class Screen {
  const Screen({
    required this.id,
    required this.api,
    required this.open,
    this.settles = true,
    this.nested,
  });

  /// 登记标识的前缀，也是用例名。
  final String id;

  /// 每次都要一台**新的**假服务端：调用记录是断言的一部分。
  final FakeApi Function() api;

  /// 从空树走到这个界面。会在每条登记项里各跑一次。
  final Future<void> Function(WidgetTester tester, Session session) open;

  /// 这个界面点完之后推得动帧吗。默认 true（`pumpAndSettle`）；「点完落进
  /// 员工端外壳」的那几条要置 false —— 外壳里有转不完的圈，见 [settleOrCap]。
  final bool settles;

  /// 这个界面上**藏在可点行里的按钮**（见 [nestedControls]）：键是它的标识，
  /// 值是「哪一条登记顺手把它点掉」。给了这一项（包括给空表）就打开核对：
  /// 点按过程中只要冒出一个不在表里的嵌套控件，用例就失败。
  ///
  /// 不给（null）表示这个界面不核 —— 管理端那边还没做这项登记。
  final Map<String, String>? nested;
}

/// 一条登记项。
class Coverage {
  /// 断言行为的一条：点下去应当发生什么，就断言什么。
  const Coverage(this.control, this.expectation, this.verify)
      : smokeOnly = false;

  /// 显式标注「仅验证不崩」的一条。留给那些点下去真的只是刷新一下、
  /// 没有独立可断言结果的空间；不允许留空泛条目，所以只能这样写出来。
  const Coverage.smoke(this.control, this.expectation)
      : verify = null,
        smokeOnly = true;

  /// 对应的控件标识 —— 与枚举出来的标识一字不差。
  final String control;

  /// 一行话：预期行为。
  final String expectation;

  /// 行为断言。为 null 时必须同时 [smokeOnly]。
  final Future<void> Function(TapContext context)? verify;

  final bool smokeOnly;
}

/// 给一个界面跑两项检查：登记表与页面对得上、每个控件点得动且行为如登记。
void coverScreen(Screen screen, List<Coverage> registry) {
  final bad = registry.where((c) => c.smokeOnly == (c.verify != null)).toList();
  if (bad.isNotEmpty) {
    throw ArgumentError(
      '登记表的条目要么断言行为、要么显式标 smoke：'
      '${bad.map((c) => c.control).join('、')}',
    );
  }

  group(screen.id, () {
    testWidgets('页面上的可点控件与登记表一一对齐', (tester) async {
      final opened = await _openAndEnumerate(tester, screen);
      final found = opened.found;
      final registered = registry.map((c) => c.control).toSet();
      final state = _stateDump(found, opened.api, tester, texts: opened.texts);

      final unregistered =
          found.keys.toSet().difference(registered).toList()..sort();
      final stale = registered.difference(found.keys.toSet()).toList()..sort();

      expect(
        unregistered,
        isEmpty,
        reason: '这些控件在页面上，却没有登记（补进 test/button_coverage_*_test.dart）：\n'
            '${unregistered.map((id) => '  $id  ←  ${found[id]}').join('\n')}\n$state',
      );
      expect(
        stale,
        isEmpty,
        reason: '这些登记项在页面上找不到对应控件（改名、挪走或删了？）：\n'
            '${stale.map((id) => '  $id').join('\n')}\n$state',
      );
    });

    testWidgets('每个登记控件都点得动，且行为与登记一致', (tester) async {
      final failures = <String>[];
      final seenNested = <String>{};
      final registryIds = registry.map((c) => c.control).toSet();
      for (final entry in registry) {
        final api = screen.api();
        try {
          await runWithApi(api.handler, (session) async {
            await screen.open(tester, session);
            if (screen.nested != null) seenNested.addAll(nestedControls(tester));
            final found = enumerateControls(tester);
            final control = found[entry.control];
            if (control == null) {
              failures.add(
                '${entry.control}\n  登记了，但页面上找不到这个控件。'
                '此刻有：\n${_stateDump(found, api, tester)}',
              );
              return;
            }
            await tapControl(tester, control, settle: screen.settles);
            if (entry.verify != null) {
              await entry.verify!(TapContext(tester, api, session));
            }
            if (screen.nested != null) seenNested.addAll(nestedControls(tester));
            final thrown = tester.takeException();
            if (thrown != null) {
              failures.add('${entry.control}\n  点按过程中抛了异常：$thrown');
            }
          });
        } catch (error) {
          failures.add(
            '${entry.control}（登记说：${entry.expectation}）\n'
            '  $error',
          );
        }
        await resetTree(tester);
      }

      // 藏在可点行里的按钮（枚举不到的那些）另算一笔账：册子里写了它、并且写明
      // 由哪一条登记顺手点掉，才放过。
      final nested = screen.nested;
      if (nested != null) {
        final undeclared = seenNested.difference(nested.keys.toSet()).toList();
        final unmet = nested.keys.toSet().difference(seenNested).toList();
        expect(
          undeclared,
          isEmpty,
          reason: '点按过程中冒出这些藏在可点行里的按钮，枚举不到它们、登记表比对也管不到，'
              '故必须逐个点名（`Screen.nested`）：\n'
              '${undeclared.map((id) => '  $id').join('\n')}\n'
              '点名时同时写明由哪一条登记顺手把它点掉，例如：\n'
              "  nested: {'$undeclared': '所在行那一条的标识'}",
        );
        expect(
          unmet,
          isEmpty,
          reason: '这些嵌套控件登记了，这一轮却没遇到过（改名了？行不再展开了？）：\n'
              '${unmet.map((id) => '  $id').join('\n')}',
        );
        final ghost = nested.entries
            .where((e) => !registryIds.contains(e.value))
            .map((e) => '  ${e.key}  ←  登记说由「${e.value}」点掉，可没有这一条登记')
            .toList();
        expect(
          ghost,
          isEmpty,
          reason: '嵌套控件的点名册指到了不存在的登记项上：\n${ghost.join('\n')}',
        );
      }

      expect(
        failures,
        isEmpty,
        reason: '有 ${failures.length} 条与登记不符：\n\n${failures.join('\n\n')}',
      );
    });
  });
}

/// 开界面 + 枚举。一并把假服务端与**页面上的字**交回来：对不齐时要把发过的
/// 请求、界面停在哪一态一起打出来。
///
/// 字要在 [resetTree] **之前**抄下来 —— 那之后整棵树都换了，再读只有空盒子。
Future<({Map<String, FoundControl> found, FakeApi api, List<String> texts})>
    _openAndEnumerate(
  WidgetTester tester,
  Screen screen,
) async {
  late Map<String, FoundControl> found;
  late List<String> texts;
  final api = screen.api();
  await runWithApi(api.handler, (session) async {
    await screen.open(tester, session);
    found = enumerateControls(tester);
    texts = visibleTexts(tester);
  });
  await resetTree(tester);
  return (found: found, api: api, texts: texts);
}

/// 对不齐那一刻界面的样子：控件、发过的请求、页面上的字。
///
/// 三样都要。只有控件清单时，「界面上只有刷新和重试」这种结果说明不了是
/// 取数失败还是 open 没走到位；把请求与文本一起摆出来，答案就在里面。
String _stateDump(
  Map<String, FoundControl> found,
  FakeApi api,
  WidgetTester tester, {
  List<String>? texts,
}) =>
    '此刻页面上全部可点控件：\n'
    '${found.values.map((c) => '  ${c.id}  ←  ${c.typeName}').join('\n')}\n'
    '这个界面发出去的请求：\n'
    '${api.calls.map((c) => '  $c').join('\n')}\n'
    '页面上的文本：\n'
    '  ${(texts ?? visibleTexts(tester)).join(' / ')}';
