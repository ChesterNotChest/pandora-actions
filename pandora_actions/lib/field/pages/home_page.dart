import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';

/// 员工端主页 —— 四个板块的只读总览。
///
/// 板块口径（「他人派发 / 自己创建」× 「高 / 低」）由服务端 `/api/tasks/home`
/// 直接给出，本页不自己分桶：分桶是业务判定，客户端再判一次只会多出第二套
/// 口径。排序同理 —— 服务端已按时间优先级排好并截到十条，本页原样呈现。
///
/// 版式是**两行两列的四块等大瓦片，恰好铺满可用区域**：高度由外层给定，
/// 与格里有几条任务无关 —— 空态与满态一般高。内容装不下时在**格内**滚，
/// 不把卡片撑高（撑高的话四格会散架：一行的高低全由那一格里最长的那个
/// 决定）。每格自上而下是：顶边色带 + 标题栏 + 内容区。
///
/// 任务名不换行，横向拖看全文（见 [_TaskName]）；点一条就地展开，展开态是
/// 从那一行长到铺满屏幕的高层图层，不是弹窗（见 [_TaskExpandLayer]）。
///
/// 见 openspec/specs/home-dashboard。
class FieldHomePage extends StatefulWidget {
  const FieldHomePage({super.key});

  @override
  State<FieldHomePage> createState() => _FieldHomePageState();
}

class _FieldHomePageState extends State<FieldHomePage> {
  HomePanels? _panels;
  bool _loading = true;
  String? _error;

  /// 本页被 IndexedStack 保活，切走再切回不会重走 initState，而任务可能在
  /// 别处已经变了。用「重新可见」当刷新时机，规格的「新增任务后自动出现」
  /// 便落在这里。首帧的 visible 可能是 false（初始选中的不是本页），故首次
  /// 取数也一并交给它。
  bool _visible = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = Visibility.of(context);
    final cameBack = visible && !_visible;
    _visible = visible;
    if (!visible) return;
    if (_started) {
      if (cameBack) _load(silent: true);
      return;
    }
    _started = true;
    // 推迟到本帧结束再取：didChangeDependencies 处在构建期，此刻发起只会让
    // 加载态和数据在同一帧里打架。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  /// 取四板块数据。[silent] 用于刷新：不置加载态，失败也不清掉已有数据。
  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksHomeGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        // 令牌已失效：交给会话清空并回登录页，本页不再报错。
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(res.statusCode, res.error);
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = null;
        _panels = res.body?.data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  /// 进某一格的完整内容。主页每格只有十条，全部在这里。
  void _openAll(String title, {required bool mine, required bool high}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _PanelTasksPage(title: title, mine: mine, high: high),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('主页'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _loading ? null : () => _load(silent: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: _content(),
      ),
    );
  }

  Widget _content() {
    final panels = _panels;
    if (panels == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _RetryView(
        message: _error ?? '没有取到主页数据',
        onRetry: () => _load(),
      );
    }
    return Column(
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(_pagePad, _pagePad, _pagePad, 0),
            child: _ErrorBanner(message: _error!),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 瓦片高度由可用区域算出来，**不读内容**：四格因此恒定等高，
              // 空态与满态一个样。屏矮到算不满 [_minTileHeight] 时退到那个
              // 下限，整块随之可滚 —— 这时宁可滚，也不把格子压成一条缝。
              final tileHeight = math.max(
                (constraints.maxHeight - _pagePad * 2 - _gridGap) / 2,
                _minTileHeight,
              );
              return RefreshIndicator(
                onRefresh: () => _load(silent: true),
                child: SingleChildScrollView(
                  // 撑满时也留着下拉，刷新手势才在。
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(_pagePad),
                  child: SizedBox(
                    height: tileHeight * 2 + _gridGap,
                    child: Column(
                      children: [
                        Expanded(
                          child: _panelRow(
                            left: _Panel(
                              panelKey: 'dispatchedHigh',
                              title: '他人派发 · 高',
                              mine: false,
                              high: true,
                              tasks:
                                  panels.dispatchedHigh ?? const <TaskView>[],
                              onOpenAll: () => _openAll(
                                '他人派发 · 高',
                                mine: false,
                                high: true,
                              ),
                            ),
                            right: _Panel(
                              panelKey: 'dispatchedLow',
                              title: '他人派发 · 低',
                              mine: false,
                              high: false,
                              tasks: panels.dispatchedLow ?? const <TaskView>[],
                              onOpenAll: () => _openAll(
                                '他人派发 · 低',
                                mine: false,
                                high: false,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: _gridGap),
                        Expanded(
                          child: _panelRow(
                            left: _Panel(
                              panelKey: 'createdHigh',
                              title: '自己创建 · 高',
                              mine: true,
                              high: true,
                              tasks: panels.createdHigh ?? const <TaskView>[],
                              onOpenAll: () => _openAll(
                                '自己创建 · 高',
                                mine: true,
                                high: true,
                              ),
                            ),
                            right: _Panel(
                              panelKey: 'createdLow',
                              title: '自己创建 · 低',
                              mine: true,
                              high: false,
                              tasks: panels.createdLow ?? const <TaskView>[],
                              onOpenAll: () => _openAll(
                                '自己创建 · 低',
                                mine: true,
                                high: false,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// 一横排两格。宽度对半分，高度**不在这里定** —— 由外层那两行 Expanded
  /// 对半分。所以不再需要 IntrinsicHeight 之类「让两格等高」的手法：四格的
  /// 高度本来就是同一个式子算出来的。
  Widget _panelRow({required Widget left, required Widget right}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: left),
        const SizedBox(width: _gridGap),
        Expanded(child: right),
      ],
    );
  }
}

/// 页面四周的内边距，也是四格与屏幕边缘的间距。
const double _pagePad = 12;

/// 四格之间的间距。
const double _gridGap = 12;

/// 一格的最小高度。可用区域再小也不把格子压到这个数以下（宁可整块往下滚）。
const double _minTileHeight = 150;

/// 一个板块。标题可点，进该格的完整内容 ——
/// openspec/specs/field-navigation 要求每个板块都有这个入口。
///
/// 四格的区分度只落在一条**顶边色带**上：色带按优先级着色（高＝红、低＝主题
/// 色），上下两行本身已是「他人派发 / 自己创建」的分界。之所以不往标题行里
/// 塞图标或条数，是因为两列并排时标题行已经很窄（360dp 屏上每格约 146dp），
/// 再添一个元素就会把「他人派发 · 低」这类标题挤成省略号 —— 而标题正是这一
/// 格的身份。色带不占宽度。
///
/// 内容区固定占满剩下的高度（`Expanded`），条数再多也只在格里滚 —— 卡片高度
/// 因此恒等于外层分给它的那一份，四格永远等高。
class _Panel extends StatelessWidget {
  const _Panel({
    required this.panelKey,
    required this.title,
    required this.mine,
    required this.high,
    required this.tasks,
    required this.onOpenAll,
  });

  /// 稳定的标识，只给测试量「哪一格、多大」用。四格的标题会变、位置会挪，
  /// 拿标题当键不如拿它当键。
  final String panelKey;

  final String title;

  /// 本格「谁派的」口径：true＝自己创建，false＝他人派发。只为空格子的
  /// 那句说明用；数据分桶仍由服务端给。
  final bool mine;

  /// 本格的优先级口径。整格同优先级，故任务行不必逐条重复它。
  final bool high;

  final List<TaskView> tasks;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      key: ValueKey<String>('panel-$panelKey'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶边色带。Card 已 clip，两角自然跟着圆。
          Container(
            height: 3,
            color: high ? scheme.error : scheme.primary,
          ),
          InkWell(
            onTap: onOpenAll,
            child: Padding(
              // 右边少留一点：那颗 chevron 自带视觉留白。
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '全部',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.primary),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: scheme.primary),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: tasks.isEmpty
                ? _EmptyPanel(mine: mine, high: high)
                : ListView.separated(
                    // 左右留出与标题栏一致的边距：内容不贴着卡片边框。
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) =>
                        _TaskTile(task: tasks[index], highPanel: high),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 空格子。四格口径不同，空的原因也不同，故除「暂无任务」外再说一句这一格
/// 收的是什么 —— 只写四个字的话，用户不知道是没数据还是没找对地方。
///
/// 竖直居中、且套一层滚动：格子高度是外层定的，屏矮到装不下时宁可滚，
/// 也不冒溢出那条黄黑相间。
class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.mine, required this.high});

  final bool mine;
  final bool high;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final who = mine ? '你创建的' : '别人派给你的';
    final priority = high ? '高' : '低';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 22, color: scheme.outlineVariant),
            const SizedBox(height: 6),
            Text(
              '暂无任务',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: scheme.outline),
            ),
            const SizedBox(height: 2),
            Text(
              '$who$priority优先级任务\n会出现在这里',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: scheme.outlineVariant, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一条任务。点一下就地展开：详情 + 挂在该任务下的日志条。
///
/// 展开**不是弹窗**：没有 push 路由、没有 `showDialog`，只是往 `Overlay` 里
/// 插一块面板，从这一行此刻的位置与尺寸长到铺满屏幕，再点一下原路缩回来
/// （见 [_TaskExpandLayer]）。行本身只负责把「起点矩形」量出来交给它。
///
/// 一行的横向排布是**恒定一行高**的：名字单行、长了就横向拖（[_TaskName]），
/// 状态与截止另起一行小字。名字若换行，格子里每一行的高低就会随名字长短
/// 参差不齐 —— 两列并排时每格只有一百多 dp 宽，长名字几乎必然折行。
class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.highPanel});

  final TaskView task;

  /// 所在格的优先级口径。整格同优先级，故任务行不再逐条重复一个「高 / 低」
  /// 标签 —— 那是噪音。只有**与所在格不符**时才把它显出来（服务端数据若
  /// 有漂移，不该因为标签被省掉而无从察觉）。
  final bool highPanel;

  /// 展开这一条：量出本行在屏幕上的矩形，交给高层图层当起点。
  void _expand(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    final overlay = Overlay.of(context);
    late final OverlayEntry entry;
    var removed = false;
    void dismiss() {
      if (removed) return;
      removed = true;
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => _TaskExpandLayer(
        task: task,
        highPanel: highPanel,
        origin: origin,
        onDismissed: dismiss,
      ),
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = this.task;
    final name = task.name?.trim();
    final status = task.status?.trim();
    final priority = task.priority;
    // 与所在格口径不符时才显示（见 highPanel 的说明）。
    final offPanel = priority != null &&
        priority.isNotEmpty &&
        (priority == '高') != highPanel;
    final entryCount = task.entryCount ?? 0;
    return InkWell(
      key: ValueKey<String>('task-${task.id ?? task.name}'),
      onTap: () => _expand(context),
      child: Padding(
        // 上下留白多一点：一行里名字、状态、截止三层，挤在一起就成了「太挤」
        // 那条反馈。
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _TaskName(
                    text: (name == null || name.isEmpty) ? '未命名任务' : name,
                    // 任务名给最重的一档：一行里先看到的是「是什么事」，
                    // 状态与截止是它的注脚。
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                    fadeColor: theme.colorScheme.surface,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.open_in_full, size: 13, color: scheme.outline),
              ],
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (status != null && status.isNotEmpty)
                  _Tag(
                    text: status,
                    // 「已关闭」压成灰色：既已结束，就不该和进行中的抢眼。
                    color: _isClosed(task) ? scheme.outline : scheme.primary,
                  ),
                if (offPanel)
                  _Tag(
                    text: priority,
                    color: priority == '高' ? scheme.error : scheme.outline,
                  ),
                Text(
                  _deadlineText(task),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: _deadlineColor(scheme, task),
                    fontWeight: _isUrgent(task) ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
            // 有没有日志条一眼可见 —— 这决定要不要展开看。没有就不占版面。
            if (entryCount > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.article_outlined, size: 12, color: scheme.outline),
                  const SizedBox(width: 3),
                  Text(
                    '日志 $entryCount 条',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.outline),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 任务名：**单行，不换行**，字号再长也横着排。
///
/// 名字比格子宽时，手指按上去左右拖就能看完；右边压一层渐隐，提示「还有」。
/// 渐隐**只在真的还有内容时才出现** —— 一直挂着会把名字末尾那几个字永远
/// 盖住，拖到底也读不全。判断要在布局之后才有（`maxScrollExtent` 是布局的
/// 产物），故 build 末尾补一帧再判。
class _TaskName extends StatefulWidget {
  const _TaskName({
    required this.text,
    required this.style,
    required this.fadeColor,
  });

  final String text;
  final TextStyle? style;

  /// 渐隐要融进的那一层底色 —— 它盖在名字上，颜色必须与名字背后的底色一致。
  final Color fadeColor;

  @override
  State<_TaskName> createState() => _TaskNameState();
}

class _TaskNameState extends State<_TaskName> {
  final ScrollController _controller = ScrollController();
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sync);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync() {
    final more = _hasMore();
    if (more != _more && mounted) setState(() => _more = more);
  }

  bool _hasMore() {
    if (!_controller.hasClients) return false;
    final position = _controller.position;
    return position.maxScrollExtent - position.pixels > 0.5;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    return SizedBox(
      // 撑满整行：渐隐要贴在格子的右边缘，而不是名字自己的右边缘。
      width: double.infinity,
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            // 回弹会把名字挪出格子，钳住更稳；纵向的拖动仍交给外面那层列表。
            physics: const ClampingScrollPhysics(),
            child: Text(
              widget.text,
              maxLines: 1,
              softWrap: false,
              style: widget.style,
            ),
          ),
          if (_more)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 20,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        widget.fadeColor.withValues(alpha: 0),
                        widget.fadeColor,
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 任务展开态的高层图层。
///
/// **不是弹窗**：不 push 路由、不用 `showDialog`，只是一块插进 `Overlay` 的
/// 面板 —— 所以页面栈上什么都没多出来，返回键、路由观察者都不受影响。
///
/// 动效的要点是**起点**：[origin] 是那一行此刻在屏幕上的矩形，面板从它长到
/// 铺满屏幕（[Rect.lerp]），圆角一并从行的小圆角收到零。收的时候原路缩回，
/// 视觉上就是「收回那一行」。内容始终按终态尺寸排版、只是被外面这层裁出来，
/// 故整个过程里文字不会重排（重排会看到字在跳）。
///
/// 铺满屏幕指的是**面板与遮罩铺满**，内容不跟着顶到边：面板自身铺到状态栏
/// 底下，标题与右上角那句提示就会和系统的时间、电量叠在一起（真机上撞见过）。
/// 故内容按 [MediaQuery.paddingOf] 让开安全区 —— 只加内边距，图层本身不缩，
/// 起点矩形 [origin] 也不含这份内边距（含了动画就会从错位的地方长出来）。
class _TaskExpandLayer extends StatefulWidget {
  const _TaskExpandLayer({
    required this.task,
    required this.highPanel,
    required this.origin,
    required this.onDismissed,
  });

  final TaskView task;
  final bool highPanel;

  /// 起点：那一行在屏幕坐标系里的矩形。
  final Rect origin;

  /// 收起动画播完之后才回调 —— 调用方据此把 OverlayEntry 摘掉。
  final VoidCallback onDismissed;

  @override
  State<_TaskExpandLayer> createState() => _TaskExpandLayerState();
}

class _TaskExpandLayerState extends State<_TaskExpandLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// null 表示还没取过 —— 与「取到但是空的」是两回事，前者要说话，后者不
  /// 占版面。
  List<JournalEntryView>? _entries;
  bool _loadingEntries = false;
  String? _entriesError;
  bool _closing = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // 推迟到本帧结束再取：didChangeDependencies 处在构建期，此刻发起只会让
    // 加载态和数据在同一帧里打架。见 home_page.dart 里同一处说明。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadEntries();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 收起。先把动画倒着播完再摘图层 —— 直接摘就是「啪」一下消失，起点那行
  /// 也就不起作用了。
  void _dismiss() {
    if (_closing) return;
    _closing = true;
    _controller.reverse().then((_) {
      if (mounted) widget.onDismissed();
    });
  }

  Future<void> _loadEntries() async {
    final taskId = widget.task.id;
    if (taskId == null) {
      // 没有 id 就没有可取的日志条，按「一条都没有」处理。
      setState(() => _entries = const <JournalEntryView>[]);
      return;
    }
    final session = SessionScope.of(context);
    setState(() {
      _loadingEntries = true;
      _entriesError = null;
    });
    try {
      final res = await session.api.apiTasksIdEntriesGet(id: taskId);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loadingEntries = false;
          _entriesError = _failureText(res.statusCode, res.error);
        });
        return;
      }
      setState(() {
        _loadingEntries = false;
        _entries = res.body?.data ?? const <JournalEntryView>[];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingEntries = false;
        _entriesError = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final full = Offset.zero & MediaQuery.sizeOf(context);
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        final t = _t.value;
        return Stack(
          children: [
            // 遮罩：把下层压暗，面板才是「浮起来」的那一块。点它收起。
            Positioned.fromRect(
              rect: full,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.45 * t),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: Rect.lerp(widget.origin, full, t)!,
              child: ClipRRect(
                key: const ValueKey<String>('task-expand-panel'),
                borderRadius: BorderRadius.lerp(
                  BorderRadius.circular(12),
                  BorderRadius.zero,
                  t,
                )!,
                child: Material(
                  color: scheme.surface,
                  elevation: 8 * t,
                  child: GestureDetector(
                    // 面板上点哪儿都收起 —— 交互是「点击收起」，不设关闭键。
                    // 拖动不触发 onTap，故内容照样能滚。
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                    child: OverflowBox(
                      // 内容按**终态尺寸**排版，只由外面这层裁出来：整段过程
                      // 里文字不重排，看着是「长出来」而不是「撑变形」。
                      alignment: Alignment.topLeft,
                      minWidth: full.width,
                      maxWidth: full.width,
                      minHeight: full.height,
                      maxHeight: full.height,
                      child: SizedBox(
                        width: full.width,
                        height: full.height,
                        child: _detail(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detail(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // 面板铺满整屏（含状态栏、底部手势条那两条），内容得自己让开：标题落在
    // 状态栏下方，列表尾巴不钻进底部那条。加在内容这一侧，面板与遮罩照旧
    // 铺满，`Rect.lerp` 的起点仍是那一行的矩形。
    final insets = MediaQuery.paddingOf(context);
    final task = widget.task;
    final name = task.name?.trim();
    final detail = task.detail?.trim();
    final status = task.status?.trim();
    final priority = task.priority;
    final assignees = <String>[
      for (final a in task.assignees ?? const <NamedRef>[])
        if ((a.name ?? '').isNotEmpty) a.name!,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 18 + insets.top, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  (name == null || name.isEmpty) ? '未命名任务' : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 10),
              // 没有关闭键，这句就是那条出路 —— 得让人一眼看到。
              Text(
                '点任意处收起',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: scheme.outline),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 28 + insets.bottom),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // 展开到整屏，格子那层「整格同优先级、故不逐条重复」的省
                  // 略不再成立，这里把优先级明白写出来。
                  _Tag(
                    text: (priority == null || priority.isEmpty)
                        ? (widget.highPanel ? '高' : '低')
                        : priority,
                    color: (priority == '高' ||
                            (priority == null && widget.highPanel))
                        ? scheme.error
                        : scheme.primary,
                  ),
                  if (status != null && status.isNotEmpty)
                    _Tag(
                      text: status,
                      color: _isClosed(task) ? scheme.outline : scheme.primary,
                    ),
                  if (task.source != null)
                    _Tag(text: task.source!, color: scheme.outline),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                (detail == null || detail.isEmpty) ? '无详情' : detail,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _field(context, '来源', task.source),
              _field(context, '创建者', task.creatorName),
              _field(context, '开始', _dateTimeText(task.startTime)),
              _field(context, '截止', _dateTimeText(task.endTime)),
              _field(
                context,
                '关联人',
                assignees.isEmpty ? '无' : assignees.join('、'),
              ),
              _field(context, '日志条', '${task.entryCount ?? 0} 条'),
              _entriesSection(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(BuildContext context, String label, String? value) {
    final theme = Theme.of(context);
    final text = (value == null || value.isEmpty) ? '—' : value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$label：$text',
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }

  /// 日志条：有则展示、无则不展示（规格原话）。任务可以先建、日志后到，
  /// 故两者各自独立。
  Widget _entriesSection(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_loadingEntries) {
      return const Padding(
        padding: EdgeInsets.only(top: 10),
        child: Row(
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('正在取日志条…', style: TextStyle(fontSize: 11)),
          ],
        ),
      );
    }
    final error = _entriesError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                error,
                style: theme.textTheme.labelSmall?.copyWith(color: scheme.error),
              ),
            ),
            TextButton(
              onPressed: _loadEntries,
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    final entries = _entries;
    if (entries == null || entries.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('日志条', style: theme.textTheme.titleSmall),
        for (final entry in entries) _entryCard(context, entry),
      ],
    );
  }

  Widget _entryCard(BuildContext context, JournalEntryView entry) {
    final theme = Theme.of(context);
    final content = entry.content?.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _dateTimeText(entry.createdAt),
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 2),
          Text(
            (content == null || content.isEmpty) ? '（无内容）' : content,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// 某一格的完整内容。
///
/// `/api/tasks/home` 每格只回十条（截断在服务端），要看全部得另取：
/// `/api/tasks` 给的是当前用户可见的全部任务，本页按与板块同一口径
/// （来源 × 优先级）在本地筛，于是「完整内容」恒为那一格的超集。
///
/// 判据用的是 source 与 priority 两个展示值 —— 契约里没有枚举码，
/// 「公司 / 个人」与「高 / 低」是仅有的信号。
class _PanelTasksPage extends StatefulWidget {
  const _PanelTasksPage({
    required this.title,
    required this.mine,
    required this.high,
  });

  final String title;
  final bool mine;
  final bool high;

  @override
  State<_PanelTasksPage> createState() => _PanelTasksPageState();
}

class _PanelTasksPageState extends State<_PanelTasksPage> {
  List<TaskView>? _tasks;
  bool _loading = true;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await session.api.apiTasksGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(res.statusCode, res.error);
        });
        return;
      }
      // 服务端给的就是时间优先级序，筛完仍是这个序，不重排。
      final all = res.body?.data ?? const <TaskView>[];
      setState(() {
        _loading = false;
        _error = null;
        _tasks = [
          for (final task in all)
            if (_isMine(task) == widget.mine &&
                _isHigh(task) == widget.high)
              task,
        ];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: Text(widget.title),
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: _content(),
      ),
    );
  }

  Widget _content() {
    final tasks = _tasks;
    if (tasks == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _RetryView(
        message: _error ?? '没有取到任务',
        onRetry: () => _load(),
      );
    }
    if (tasks.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(
            child: Text(
              '该板块暂无任务',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) =>
          _TaskTile(task: tasks[index], highPanel: widget.high),
    );
  }
}

/// 任务是「自己创建」还是「他人派发」——服务端算好放在 source 上的相对判定。
bool _isMine(TaskView task) => task.source == '个人';

bool _isHigh(TaskView task) => task.priority == '高';

/// 一行里最要紧的是截止：排期比优先级更能说明「什么时候要」。
///
/// 逼近的截止直接说人话 —— 「今天截止」「明天截止」「逾期 3 天」一眼就知道
/// 该先看哪条；远期的才退回「截止 9-30」这种绝对日期。
String _deadlineText(TaskView task) {
  final end = task.endTime;
  if (end == null) return '无截止';
  final days = _daysFromToday(end);
  if (days < 0) {
    return _isClosed(task) ? '已于 ${end.month}-${end.day} 截止' : '逾期 ${-days} 天';
  }
  if (days == 0) return '今天截止';
  if (days == 1) return '明天截止';
  return '截止 ${end.month}-${end.day}';
}

/// 截止的着色：逾期＝红（已关闭的不算逾期，它已经结束了），今明两天＝主题色
/// （值得先看），其余保持灰。
Color _deadlineColor(ColorScheme scheme, TaskView task) {
  final end = task.endTime;
  if (end == null) return scheme.outline;
  final days = _daysFromToday(end);
  if (days < 0) return _isClosed(task) ? scheme.outline : scheme.error;
  if (days <= 1) return scheme.primary;
  return scheme.outline;
}

/// 今明两天截止、或已逾期未关闭 —— 这一档的截止文本再加粗，扫一眼就能挑出来。
bool _isUrgent(TaskView task) {
  final end = task.endTime;
  if (end == null) return false;
  final days = _daysFromToday(end);
  if (days < 0) return !_isClosed(task);
  return days <= 1;
}

bool _isClosed(TaskView task) => task.status == '已关闭';

/// 距今还有几天（只到日）。按 UTC 相减：本地时区若实行夏令时，差 24 小时
/// 会算成 23 小时，整天数跟着少一天。
int _daysFromToday(DateTime end) {
  final now = DateTime.now();
  final a = DateTime.utc(end.year, end.month, end.day);
  final b = DateTime.utc(now.year, now.month, now.day);
  return a.difference(b).inDays;
}

/// 标签。底色按 [color] 浅填 —— 只描边的话在浅底与窄栏里都太弱。
class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: color),
      ),
    );
  }
}

/// 列表还能用、只是刷新失败时的一条提示横幅：不清屏，别把已经看到的数据
/// 换成一张错误页。
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
      ),
    );
  }
}

class _RetryView extends StatelessWidget {
  const _RetryView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 把非 2xx 的响应翻成一句给人看的话。
///
/// 客户端的装配处没装 errorConverter，故失败时 `res.body` 恒为 null、
/// `res.error` 是原始响应体。服务端的错误体与成功体同构
/// （`{success, data, error}`），所以把它当 JSON 解一次就能拿到服务端写的
/// 那句话；解不开时退回状态码。
String _failureText(int statusCode, Object? error) {
  if (error is String && error.isNotEmpty) {
    try {
      final body = jsonDecode(error);
      if (body is Map) {
        final detail = body['error'];
        if (detail is Map) {
          final message = detail['message'];
          if (message is String && message.isNotEmpty) return message;
        }
      }
    } catch (_) {
      // 不是 JSON 就当作纯文本，例如网关回的错误页。
    }
  }
  return '请求失败（HTTP $statusCode）';
}

/// 时间一律按本地时区呈现：服务端给的是 LocalDateTime，没有时区可言。
String _dateTimeText(DateTime? value) {
  if (value == null) return '未设置';
  return '${value.year}-${_two(value.month)}-${_two(value.day)} '
      '${_two(value.hour)}:${_two(value.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');
