import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';

const List<String?> _tagColors = <String?>[
  '#5D4037',
  '#38877D',
  '#F0AD3F',
  '#70259C',
  null,
];

const String _agenda =
    '十一月协同验收\n'
    '核对月视图的跨日任务跨度\n'
    '检查通知、标签与个人事项\n'
    '记录验收结论并完成归档';

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

Widget _host(Widget child, Brightness brightness) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: CheerfulTheme.of(Brightness.light),
  darkTheme: CheerfulTheme.of(Brightness.dark),
  themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
  home: Scaffold(body: Center(child: child)),
);

HomeTaskSummary _task({String? tagHex, List<TagLabel> tags = const []}) =>
    HomeTaskSummary(
      id: 'tag-readability',
      title: '标签底色上的任务标题',
      status: TaskStatus.ongoing,
      dueAt: DateTime(2026, 11, 20),
      tagColorHex: tagHex,
      tags: tags,
    );

void main() {
  testWidgets('任务卡普通态按首标签最终底色取可读标题、日期和图标', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      for (final String? tagHex in _tagColors) {
        await tester.pumpWidget(
          _host(
            HomeTaskTile(
              task: _task(tagHex: tagHex),
              onOpen: () {},
            ),
            brightness,
          ),
        );
        await tester.pump();

        final Finder tile = find.byType(HomeTaskTile);
        final Material card = tester.widget<Material>(
          find.descendant(of: tile, matching: find.byType(Material)).first,
        );
        final Color fill = card.color!;

        final Text title = tester.widget<Text>(
          find.descendant(of: tile, matching: find.text('标签底色上的任务标题')),
        );
        expect(
          _contrast(title.style!.color!, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex 标题',
        );

        final Text due = tester.widget<Text>(
          find.descendant(
            of: tile,
            matching: find.text(AppDate.day(DateTime(2026, 11, 20))),
          ),
        );
        expect(
          _contrast(due.style!.color!, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex 日期',
        );

        final PaperIcon icon = tester.widget<PaperIcon>(
          find.descendant(of: tile, matching: find.byType(PaperIcon)).first,
        );
        expect(
          _contrast(icon.color!, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex 状态图标',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('任务看板展开条目标签胶囊按父级标签底色实际alphaBlend取字色', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      for (final String tagHex in <String>['#5D4037', '#F0AD3F', '#70259C']) {
        const TagLabel tag = TagLabel(1, '验收', '#38877D');
        await tester.pumpWidget(
          _host(
            HomeTaskTile(
              task: _task(tagHex: tagHex, tags: <TagLabel>[tag]),
              expanded: true,
              onOpen: () {},
            ),
            brightness,
          ),
        );
        await tester.pump();

        final Finder tile = find.byType(HomeTaskTile);
        final Material card = tester.widget<Material>(
          find.descendant(of: tile, matching: find.byType(Material)).first,
        );
        final Color fill = card.color!;
        final Color actualPill = Color.alphaBlend(
          const Color(0xFF38877D).withValues(alpha: .12),
          fill,
        );
        final Text label = tester.widget<Text>(
          find.descendant(
            of: tile,
            matching: find.byWidgetPredicate(
              (Widget widget) => widget is Text && widget.textSpan != null,
            ),
          ),
        );
        expect(
          _contrast(label.style!.color!, actualPill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex -> 标签胶囊',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页compact预览条遇到深色标签仍保留tag底色并取可读前景', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      for (final String? tagHex in _tagColors) {
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 220,
              height: 24,
              child: HomeTaskTile(
                task: _task(tagHex: tagHex),
                compactPreview: true,
                onOpen: () {},
              ),
            ),
            brightness,
          ),
        );
        await tester.pump();

        final Finder tile = find.byType(HomeTaskTile);
        final DecoratedBox box = tester.widget<DecoratedBox>(
          find.descendant(of: tile, matching: find.byType(DecoratedBox)).first,
        );
        final Color fill = (box.decoration as BoxDecoration).color!;
        final Text title = tester.widget<Text>(
          find.descendant(of: tile, matching: find.text('标签底色上的任务标题')),
        );
        expect(
          _contrast(title.style!.color!, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex compact 标题',
        );
        final PaperIcon icon = tester.widget<PaperIcon>(
          find.descendant(of: tile, matching: find.byType(PaperIcon)),
        );
        expect(
          _contrast(icon.color!, fill),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness / $tagHex compact 图标',
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('事件纪每条使用主题表面70%半透明底，正文与展开动作可读', (tester) async {
    for (final Brightness brightness in Brightness.values) {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 358,
            child: NumberedGoalTile(
              key: ValueKey<Brightness>(brightness),
              goal: const HomeGoalSummary(id: 'g-agenda', text: _agenda),
              ordinal: 1,
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
          brightness,
        ),
      );
      await tester.pumpAndSettle();

      final Finder tile = find.byType(NumberedGoalTile);
      final BuildContext context = tester.element(tile);
      final AppColors colors = AppTheme.colors(context);
      final Color overlay = NumberedGoalTile.background(context);
      final Color actualFill = NumberedGoalTile.resolvedBackground(context);
      final DecoratedBox background = tester.widget<DecoratedBox>(
        find.descendant(of: tile, matching: find.byType(DecoratedBox)).first,
      );
      final BoxDecoration decoration = background.decoration as BoxDecoration;
      expect(decoration.color, overlay);
      expect(overlay.a, closeTo(.70, .001));
      expect(overlay, colors.surface.withValues(alpha: .70));
      expect(decoration.border!.top.color, colors.hairline);

      final Text body = tester.widget<Text>(
        find.descendant(
          of: tile,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is Text &&
                widget.textSpan != null &&
                widget.textSpan!.toPlainText().contains('记录验收结论'),
          ),
        ),
      );
      final TextSpan bodySpan =
          (body.textSpan! as TextSpan).children!.last as TextSpan;
      expect(
        _contrast(bodySpan.style!.color!, actualFill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 事件纪正文',
      );
      expect(
        bodySpan.style!.color,
        colors.ink,
        reason: '$brightness 对比足够时保留主题正文原色',
      );
      final TextButton toggle = tester.widget<TextButton>(
        find.byType(TextButton),
      );
      final Color actionInk = toggle.style!.foregroundColor!.resolve(
        <WidgetState>{},
      )!;
      expect(
        _contrast(actionInk, actualFill),
        greaterThanOrEqualTo(4.5),
        reason: '$brightness 事件纪展开动作',
      );
      expect(actionInk, colors.inkMuted, reason: '$brightness 对比足够时保留主题次要文字原色');
      expect(find.text('展开全文'), findsOneWidget);

      await tester.tap(find.text('展开全文'));
      await tester.pump();
      expect(find.text('收起'), findsOneWidget);
      expect(
        tester
            .widget<RichText>(
              find.descendant(of: tile, matching: find.byType(RichText)).first,
            )
            .maxLines,
        isNull,
      );
    }
    expect(tester.takeException(), isNull);
  });
}
