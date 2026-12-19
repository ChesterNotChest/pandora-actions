import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/tag_labels.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

void main() {
  for (final style in FieldVisualStyle.values) {
    for (final brightness in Brightness.values) {
      group('$style · $brightness', () {
        final theme = style.theme(brightness);
        final cheerful = style == FieldVisualStyle.cheerful;
        Widget host(Widget child) => MaterialApp(
          theme: theme,
          home: Scaffold(body: Center(child: child)),
        );
        testWidgets('员工端不受影响 · 导航图标并排展示与手绘图标位于列表中', (tester) async {
          await tester.pumpWidget(
            host(
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PaperIcon(PaperGlyph.home),
                  Text('首页'),
                  PaperIcon(PaperGlyph.journal),
                  Text('日志'),
                ],
              ),
            ),
          );
          final c = theme.extension<AppColors>()!;
          expect(c.isAdminLight, isFalse);
          expect(theme.extension<CheerfulSkin>() != null, cheerful);
          expect(
            find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is PaperIconPainter,
            ),
            findsNWidgets(2),
          );
          expect(
            tester.getCenter(find.byType(PaperIcon).first).dy,
            tester.getCenter(find.text('首页')).dy,
          );
          expect(find.byIcon(Icons.home_outlined), findsNothing);
        });
        testWidgets('普通主题与显式详情按钮边界保持 · 两种员工主题共用紧凑外观', (tester) async {
          await tester.pumpWidget(
            host(
              Column(
                children: [
                  PaperButton(label: '默认', onPressed: () {}),
                  PaperButton(label: '申请验收', cartoon: true, onPressed: () {}),
                ],
              ),
            ),
          );
          for (final label in ['默认', '申请验收']) {
            final action = find.widgetWithText(PaperButton, label);
            final inner = find.descendant(
              of: action,
              matching: find.byType(AnimatedContainer),
            );
            final shape =
                tester.widget<AnimatedContainer>(inner).decoration!
                    as BoxDecoration;
            final cartoon = cheerful || label == '申请验收';
            expect(
              shape.borderRadius,
              BorderRadius.circular(cartoon ? 12 : 24),
            );
            expect(shape.boxShadow != null, cartoon);
            expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
          }
        });
        testWidgets('窄屏大字下按钮可操作', (tester) async {
          int calls = 0;
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            host(
              MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: PaperButton(
                  label: '确认保存全部更改并重新申请验收',
                  cartoon: true,
                  onPressed: () {
                    calls++;
                  },
                ),
              ),
            ),
          );
          final button = find.byType(PaperButton);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
          expect(
            tester.widget<Text>(find.text('确认保存全部更改并重新申请验收')).softWrap,
            isTrue,
          );
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(calls, 1);
          expect(tester.takeException(), isNull);
        });
        testWidgets('两主题显示同一任务 · 颜色不被推断成业务规则', (tester) async {
          await tester.pumpWidget(
            host(const TaskStatusChip(status: TaskStatus.ongoing)),
          );
          expect(find.text('进行中'), findsOneWidget);
          expect(find.text('已完成'), findsNothing);
        });
        testWidgets('任务表格标签使用有界紧凑尺寸', (tester) async {
          await tester.pumpWidget(
            host(
              const TagLabels(
                tags: [TagLabel(1, '产品', '#C8E9BC')],
                compact: true,
              ),
            ),
          );
          final wrap = tester.widget<Wrap>(find.byType(Wrap));
          final chip = tester.widget<Container>(find.byType(Container));
          final text = tester.widget<Text>(find.byType(Text)).style!;
          expect((wrap.spacing, wrap.runSpacing), (4, 2));
          expect((text.fontSize, text.height), (12, 1.3));
          expect(
            chip.padding,
            const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          );
          expect(
            (chip.decoration! as BoxDecoration).borderRadius,
            BorderRadius.circular(8),
          );
        });
        if (brightness == Brightness.light) {
          test('无标签与已有标签', () {
            final c = theme.extension<AppColors>()!;
            for (final hex in ['C8E9BC', 'FFDAA1']) {
              expect(
                c.tagTint('#$hex'),
                Color(0xff000000 | int.parse(hex, radix: 16)),
              );
            }
            expect(c.tagTint(null), const Color(0xffe5e8e5));
          });
        }
        if (cheerful) {
          testWidgets('卡通主题自动覆盖全部文字动作按钮 · 弹窗按钮继承主题且保持交互', (tester) async {
            await tester.pumpWidget(
              host(
                Builder(
                  builder: (context) => PaperButton(
                    label: '打开',
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          actions: [
                            const PaperButton(label: '禁用', onPressed: null),
                            PaperButton(
                              label: '取消',
                              onPressed: () => Navigator.of(dialog).pop(),
                            ),
                            FilledButton(
                              onPressed: () {},
                              child: const Text('确定'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
            await tester.tap(find.text('打开'));
            await tester.pumpAndSettle();
            expect(
              CheerfulSkin.enabled(tester.element(find.byType(AlertDialog))),
              isTrue,
            );
            final surface = find.descendant(
              of: find.widgetWithText(PaperButton, '取消'),
              matching: find.byType(AnimatedContainer),
            );
            expect(
              (tester.widget<AnimatedContainer>(surface).decoration!
                      as BoxDecoration)
                  .boxShadow,
              isNotEmpty,
            );
            await tester.tap(find.text('禁用'));
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsOneWidget);
            await tester.tap(find.text('取消'));
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
          });
        }
      });
    }
  }
}
