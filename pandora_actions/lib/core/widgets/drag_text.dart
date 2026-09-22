import 'package:flutter/material.dart';

/// 一行放不下的内容 —— **按住左右拖**看全部，右边还有内容时压一层渐隐。
///
/// openspec/specs/design-language 有两处管着它：其一，「放不下的单行文本可横向
/// 拖动查看」，且不得以截断或折行作为唯一手段；其二，「拖动手势在各处一致」，
/// 同一种「内容放不下」在各页面用同一种手势与同一套视觉提示。故实现只留这一
/// 份：主页的任务名、日志页的引用任务、新任务表单里的长文本都引用它 —— 三处
/// 各写一份时，各自演化就会漂，而规格要的恰恰是它们不漂。
///
/// 这里收的是**机制**那一档：内容是什么由 [child] 给。放不下的是**单行文本**
/// 时用 [DragText]，它把「不换行」的规矩一并收了进来。
///
/// 渐隐**只在真的还有内容时才出现**：常挂的提示会把末尾那几个字永远盖住，
/// 拖到底也读不全，恰好破坏了本条要保障的东西。判断因此只能发生在布局之后
/// ——「右边还有没有」是滚动位置的属性（见 [_DragStripState._hasMore]）。
///
/// 提示不靠颜色单独表意：渐隐是融进底色的**一块边缘**，位置固定在右边 ——
/// 与「没有更多了」的差别是它在不在，而不是它什么色。
class DragStrip extends StatefulWidget {
  const DragStrip({super.key, required this.child, required this.fadeColor});

  /// 这一行里的内容。宽度由内容自己撑开，超出的部分靠拖。
  final Widget child;

  /// 渐隐要融进的那一层底色 —— 它盖在内容上，颜色必须与内容背后的底色一致。
  final Color fadeColor;

  @override
  State<DragStrip> createState() => _DragStripState();
}

class _DragStripState extends State<DragStrip> {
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

  /// 右边此刻还压着内容吗。
  ///
  /// 判据取**滚动位置的剩余量**（`maxScrollExtent - pixels`），不取事先算出来的
  /// 宽度，理由有两条。其一，这里要答的问题是「此刻右边还有没有东西」，拖到底
  /// 就该没有 —— 那是滚动位置的属性；按文本宽度事先算，只能答「内容比框宽」，
  /// 答不了这个，最后还是得回头看滚动位置，等于养了两套口径。其二，
  /// `maxScrollExtent` 是**已经排好版的那段内容**量出来的：字体回退、系统字号
  /// 缩放、字距都算在内；自己再拿 TextPainter 复算一遍就是第二遍排版，迟早与
  /// 真实排版差上一点点，那时提示会早一步或晚一步出现。代价是它要等布局完成
  /// 才有，故在 build 末尾补一帧再判。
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
      // 撑满整行：渐隐要贴在这一行的右边缘，而不是内容自己的右边缘。
      width: double.infinity,
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            // 回弹会把内容挪出这一行，钳住更稳；纵向的拖动仍交给外面那层列表。
            physics: const ClampingScrollPhysics(),
            child: widget.child,
          ),
          if (_more)
            Positioned(
              // 用例按它认「右边还压着内容」这件事（日历里那两条纵向提示同理）。
              // 没有这个键，用例只能按「一个带渐变的 Container」去猜 —— 换一种
              // 画法它就认不出了，而这正是本条最该被钉住的地方。
              key: const ValueKey<String>('drag-more'),
              right: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: _fadeWidth,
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

/// 单行文本那一档：**不换行、不截断**，放宽了就拖。
///
/// 「不换行」与机制绑在一起收在这里，而不是让每处自己写 `maxLines: 1,
/// softWrap: false`：漏写一次，那一处的名字就会折行，而折行不只是不好看 ——
/// 它会撑高所在容器（等大定高的瓦片里尤其明显），正是规格禁掉的那种做法。
class DragText extends StatelessWidget {
  const DragText({
    super.key,
    required this.text,
    required this.fadeColor,
    this.style,
  });

  final String text;
  final TextStyle? style;
  final Color fadeColor;

  @override
  Widget build(BuildContext context) {
    return DragStrip(
      fadeColor: fadeColor,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );
  }
}

/// 渐隐那一块的宽度。约合两三个字：够说明「这一侧还压着内容」，又不至于把
/// 末尾挡掉太多。
const double _fadeWidth = 20;
