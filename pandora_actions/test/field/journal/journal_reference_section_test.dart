import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_reference_section.dart';

import '../../core/ui/paper_test_host.dart';
import 'support/journal_test_support.dart';

/// 引用任务区的真实 Widget 行为：固定高度、紧凑 Tag、区内滚动与刷新仲裁。
void main() {
  setUp(() {
    DragHandleClaim.instance.resetForTesting();
  });

  testWidgets('引用任务入口保留44dp命中且放大字号不裁切', (tester) async {
    var picked = 0;
    await pumpPaper(
      tester,
      JournalReferenceSection(
        references: const [],
        onRemove: (_) {},
        onOpenTask: (_) {},
        onPick: () {
          picked++;
        },
      ),
      mediaSize: const Size(320, 800),
      textScale: 1.6,
    );
    final entry = find.byKey(const Key('journal-pick-references-button'));
    final size = tester.getSize(entry);
    expect(size.height, greaterThanOrEqualTo(44));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(entry.hitTestable(), findsOneWidget);
    await tester.tap(entry);
    await tester.pump();
    expect(picked, 1);
    expect(tester.takeException(), isNull);
  });

  List<JournalTaskRef> manyReferences({int count = 8}) => <JournalTaskRef>[
    for (int i = 1; i <= count; i++)
      sampleTask(
        't$i',
        title: '任务 $i 的标题足够长以形成多行引用区域',
        status: TaskStatus.ongoing,
      ),
  ];

  testWidgets('空态与有引用时内容区同高、空态有友好说明且不新增按钮', (tester) async {
    await pumpPaper(
      tester,
      JournalReferenceSection(
        references: const <JournalTaskRef>[],
        onRemove: (_) {},
        onOpenTask: (_) {},
        onPick: () {},
      ),
      mediaSize: const Size(360, 800),
      textScale: 1.3,
    );

    final Finder empty = find.byKey(const Key('journal-reference-empty'));
    expect(empty, findsOneWidget);
    expect(
      tester.getSize(empty).height,
      JournalLayout.referenceAreaHeight,
      reason: '空态必须与有引用时同高，区域不能随条数塌缩',
    );
    expect(find.textContaining('尚未引用任务'), findsOneWidget);
    expect(find.text('尚未引用任务'), findsOneWidget);
    expect(find.byType(PaperIconButton), findsNothing, reason: '空态不新增按钮');
    expect(
      find.byKey(const Key('journal-pick-references-button')),
      findsOneWidget,
      reason: '只保留页头已有的引用入口',
    );
    expect(tester.takeException(), isNull);

    await pumpPaper(
      tester,
      JournalReferenceSection(
        references: manyReferences(),
        onRemove: (_) {},
        onOpenTask: (_) {},
        onPick: () {},
      ),
      mediaSize: const Size(360, 800),
      textScale: 1.3,
    );

    final Finder cloud = find.byKey(const Key('journal-reference-tags-scroll'));
    expect(cloud, findsOneWidget);
    expect(
      tester.getSize(cloud).height,
      JournalLayout.referenceAreaHeight,
      reason: '有引用时运行高度固定，不随条数变化',
    );
    final ScrollableState inner = tester.state<ScrollableState>(
      find.descendant(of: cloud, matching: find.byType(Scrollable)).first,
    );
    expect(inner.position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tag 视觉更紧凑但文字字号不缩小，移除仍保留 44dp 命中', (tester) async {
    const String longTitle = '跨部门联调与验收：检查日志引用任务在窄屏、放大字号和键盘弹出时的完整可读性';
    final List<String> removed = <String>[];
    final List<String> opened = <String>[];
    await pumpPaper(
      tester,
      JournalReferenceSection(
        references: <JournalTaskRef>[
          sampleTask('long', title: longTitle),
          sampleTask('short', title: '需求评审'),
        ],
        onRemove: removed.add,
        onOpenTask: opened.add,
        onPick: () {},
      ),
      mediaSize: const Size(390, 844),
    );

    final Finder tag = find.byKey(
      const ValueKey<String>('journal-reference-long'),
    );
    expect(tag, findsOneWidget);
    expect(
      tester.getSize(tag).height,
      JournalLayout.referenceTagSlotHeight,
      reason: '槽高固定 44dp，保证触控包裹层不随视觉缩小',
    );
    final Finder pill = find.byKey(
      const ValueKey<String>('journal-reference-pill-long'),
    );
    expect(pill, findsOneWidget);
    final double pillHeight = tester.getSize(pill).height;
    expect(pillHeight, lessThan(JournalLayout.referenceTagSlotHeight));
    expect(pillHeight, greaterThanOrEqualTo(32));

    final Text title = tester.widget<Text>(
      find.descendant(of: tag, matching: find.text(longTitle)).first,
    );
    expect(title.style?.fontSize, 14, reason: '只收紧留白，不把文字缩到不可读');
    expect(
      tester.getSize(tag).width,
      lessThanOrEqualTo(JournalLayout.referenceTagMaxWidth),
    );

    final Finder remove = find.byKey(
      const ValueKey<String>('journal-reference-remove-long'),
    );
    final PaperIconButton removeButton = tester.widget<PaperIconButton>(remove);
    expect(removeButton.hitSize, greaterThanOrEqualTo(44));
    expect(removeButton.semanticLabel, '移除引用：$longTitle');
    expect(tester.getSize(remove).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(remove).height, greaterThanOrEqualTo(44));

    // 长名单行横向查看仍可用；垂直方向仍由固定高度视口承接。
    final ScrollableState horizontal = tester.state<ScrollableState>(
      find.descendant(of: tag, matching: find.byType(Scrollable)).first,
    );
    expect(horizontal.position.maxScrollExtent, greaterThan(0));

    await tester.tap(find.text('需求评审'));
    await tester.pump();
    expect(opened, <String>['short']);

    await tester.tap(remove);
    await tester.pump();
    expect(removed, <String>['long']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('1.3 字号小屏：Tag 仍可读、区高固定且无布局溢出', (tester) async {
    await pumpPaper(
      tester,
      JournalReferenceSection(
        references: manyReferences(count: 6),
        onRemove: (_) {},
        onOpenTask: (_) {},
        onPick: () {},
      ),
      mediaSize: const Size(360, 800),
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
    expect(
      tester
          .getSize(find.byKey(const Key('journal-reference-tags-scroll')))
          .height,
      JournalLayout.referenceAreaHeight,
    );
    expect(find.byType(JournalReferenceTag), findsNWidgets(6));
    final Finder remove = find.byKey(
      const ValueKey<String>('journal-reference-remove-t1'),
    );
    expect(tester.getSize(remove).height, greaterThanOrEqualTo(44));
    final Text firstTitle = tester.widget<Text>(
      find
          .descendant(
            of: find.byType(JournalReferenceTag),
            matching: find.textContaining('任务'),
          )
          .first,
    );
    expect(firstTitle.style?.fontSize, 14);
    for (final RenderParagraph paragraph
        in tester.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(JournalReferenceTag),
            matching: find.byType(RichText),
          ),
        )) {
      expect(
        paragraph.size.height,
        lessThanOrEqualTo(JournalLayout.referenceTagSlotHeight),
        reason: '1.3 字号也不得在 Tag 内被垂直裁切',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('区内中段/顶部/末尾拖动都不移动整页、不触发刷新；空白处仍可刷新', (tester) async {
    int refreshes = 0;
    final RefreshController refresh = RefreshController();
    addTearDown(refresh.dispose);
    await pumpPaper(
      tester,
      _ReferencePageHarness(
        references: manyReferences(),
        refreshController: refresh,
        onRefresh: () async => refreshes += 1,
      ),
      mediaSize: const Size(390, 844),
    );

    final Finder cloud = find.byKey(const Key('journal-reference-tags-scroll'));
    final ScrollableState inner = tester.state<ScrollableState>(
      find.descendant(of: cloud, matching: find.byType(Scrollable)).first,
    );
    final ScrollableState outer = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('reference-test-page-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final Offset start = tester.getTopLeft(cloud) + const Offset(18, 18);
    final Rect pageTopBefore = tester.getRect(find.text('页面上方空白'));

    // 顶部：区内有滚动余量，从区内下拉由内层整次消费，页面不动也不刷新。
    await dragVertically(tester, start, 150);
    await tester.pumpAndSettle();
    expect(inner.position.pixels, 0);
    expect(outer.position.pixels, 0);
    expect(refresh.state?.dragOffset ?? 0, 0);
    expect(tester.getRect(find.text('页面上方空白')), pageTopBefore);
    expect(refreshes, 0);

    // 顶部向上拖：先让区内真正滚起来，外边仍不动。
    await dragVertically(tester, start, -90);
    await tester.pumpAndSettle();
    expect(inner.position.pixels, greaterThan(0));
    expect(outer.position.pixels, 0);
    expect(refreshes, 0);

    // 中段：往下拖只回滚内层，页面仍不动。
    final double middle = inner.position.pixels;
    await dragVertically(tester, start, 40);
    await tester.pumpAndSettle();
    expect(inner.position.pixels, lessThan(middle));
    expect(outer.position.pixels, 0);
    expect(refreshes, 0);

    // 末尾：继续下拉同样只由内层消费。
    inner.position.jumpTo(inner.position.maxScrollExtent);
    await tester.pump();
    final double atEnd = inner.position.pixels;
    await dragVertically(tester, start, 50);
    await tester.pumpAndSettle();
    expect(inner.position.pixels, lessThan(atEnd));
    expect(outer.position.pixels, 0);
    expect(refreshes, 0);

    // 页面空白/卡片外的起点继续下拉仍能刷新，不一刀切禁用刷新。
    await dragVertically(
      tester,
      tester.getCenter(find.text('页面上方空白')),
      kPullToRefreshThreshold + 40,
    );
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(tester.takeException(), isNull);
  });
}

/// 在一个页面级滚动列表中放入真实的引用区，验证它与下拉刷新的手势边界。
class _ReferencePageHarness extends StatelessWidget {
  const _ReferencePageHarness({
    required this.references,
    required this.onRefresh,
    this.refreshController,
  });

  final List<JournalTaskRef> references;
  final Future<void> Function() onRefresh;
  final RefreshController? refreshController;

  @override
  Widget build(BuildContext context) {
    return PullToRefresh(
      controller: refreshController,
      onRefresh: onRefresh,
      child: ListView(
        key: const Key('reference-test-page-scroll'),
        padding: const EdgeInsets.all(AppSpace.fieldPage),
        children: <Widget>[
          const SizedBox(height: 120, child: Center(child: Text('页面上方空白'))),
          JournalReferenceSection(
            references: references,
            onRemove: (_) {},
            onOpenTask: (_) {},
            onPick: () {},
          ),
          const SizedBox(height: 900),
        ],
      ),
    );
  }
}
