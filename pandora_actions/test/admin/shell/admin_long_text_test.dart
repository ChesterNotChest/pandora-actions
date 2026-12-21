import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'support/admin_shell_test_support.dart';

/// 主规格「管理端只读长文本可通过鼠标与键盘完整阅读」的行为验证。
void main() {
  const longName = '欧阳娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜娜';
  const phone = '010-0001234';

  Finder anchorTextOf(Key cellKey) => find.descendant(
    of: find.byKey(cellKey),
    matching: find.byKey(AdminOverflowText.anchorTextKey),
  );

  /// 组件自己的滚动视图（不含只读文本内部的滚动结构）。
  Finder ownScrollViewIn(Finder ancestor) => find.descendant(
    of: ancestor,
    matching: find.byType(SingleChildScrollView),
  );

  Finder ownScrollableIn(Finder ancestor) => find.descendant(
    of: ownScrollViewIn(ancestor),
    matching: find.byType(Scrollable),
  );

  Widget stage(Widget child) => MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 320, height: 40, child: child)),
    ),
  );

  group('列表中的只读单行文本', () {
    testWidgets('未超出列宽时不显示浮层', (tester) async {
      await tester.pumpWidget(stage(const AdminOverflowText(text: '张三')));
      final gesture = await hoverOver(tester, find.byType(AdminOverflowText));

      expect(find.byType(AdminFullTextOverlay), findsNothing);
      await gesture.moveTo(Offset.zero);
      await tester.pump();
    });

    testWidgets('超出列宽时保持列布局并显示省略号', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 40,
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 80, child: Text('姓名')),
                    Expanded(
                      child: AdminOverflowText(
                        key: const Key('name-cell'),
                        text: longName,
                      ),
                    ),
                    const SizedBox(width: 60, child: Text('操作')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final anchor = tester.widget<Text>(anchorTextOf(const Key('name-cell')));
      expect(anchor.data, longName);
      expect(anchor.maxLines, 1);
      expect(anchor.overflow, TextOverflow.ellipsis);

      final cellWidth = tester
          .getSize(find.byKey(const Key('name-cell')))
          .width;
      final tailBefore = tester.getRect(find.text('操作'));

      await hoverOver(tester, find.byKey(const Key('name-cell')));

      // 列布局稳定：列宽与相邻列位置不因浮层改变。
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('name-cell'))).width,
        moreOrLessEquals(cellWidth, epsilon: 0.01),
      );
      expect(tester.getRect(find.text('操作')), tailBefore);
    });

    testWidgets('悬停显示同一份完整原文', (tester) async {
      await tester.pumpWidget(
        stage(AdminOverflowText(key: const Key('name-cell'), text: longName)),
      );

      expect(find.byType(AdminFullTextOverlay), findsNothing);
      await hoverOver(tester, find.byKey(const Key('name-cell')));

      expect(find.byType(AdminFullTextOverlay), findsOneWidget);
      final overlayText = tester.widget<SelectableText>(
        find.descendant(
          of: find.byType(AdminFullTextOverlay),
          matching: find.byType(SelectableText),
        ),
      );
      expect(overlayText.data, longName);
      expect(find.text(longName), findsWidgets);
    });

    testWidgets('指针移出后浮层收起', (tester) async {
      await tester.pumpWidget(
        stage(AdminOverflowText(key: const Key('name-cell'), text: longName)),
      );
      final gesture = await hoverOver(
        tester,
        find.byKey(const Key('name-cell')),
      );
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);

      await gesture.moveTo(const Offset(1, 1));
      await tester.pumpAndSettle();

      expect(find.byType(AdminFullTextOverlay), findsNothing);
    });

    testWidgets('键盘 Tab 焦点到达时显示完整原文', (tester) async {
      await tester.pumpWidget(
        stage(AdminOverflowText(key: const Key('name-cell'), text: longName)),
      );

      expect(find.byType(AdminFullTextOverlay), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      expect(find.byType(AdminFullTextOverlay), findsOneWidget);
    });

    testWidgets('键盘焦点（可注入节点）到达时显示并可 Escape 关闭', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        stage(
          AdminOverflowText(
            key: const Key('name-cell'),
            text: longName,
            focusNode: focusNode,
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byType(AdminFullTextOverlay), findsNothing);
    });

    testWidgets('电话号码逐字符一致：不丢区号与前导零', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 60,
                height: 40,
                child: AdminOverflowText(
                  key: const Key('phone-cell'),
                  text: phone,
                  semanticsLabel: '电话号码 $phone',
                ),
              ),
            ),
          ),
        ),
      );

      final anchor = tester.widget<Text>(anchorTextOf(const Key('phone-cell')));
      expect(anchor.data, phone);
      expect(anchor.data!.startsWith('010'), isTrue);

      await hoverOver(tester, find.byKey(const Key('phone-cell')));

      final overlayText = tester.widget<SelectableText>(
        find.descendant(
          of: find.byType(AdminFullTextOverlay),
          matching: find.byType(SelectableText),
        ),
      );
      expect(overlayText.data, phone);
      expect(overlayText.data, anchor.data);
    });

    testWidgets('只读展示：组件不含可输入控件，也不回显密码', (tester) async {
      await tester.pumpWidget(
        stage(AdminOverflowText(key: const Key('cell'), text: longName)),
      );
      await hoverOver(tester, find.byKey(const Key('cell')));

      expect(
        find.descendant(
          of: find.byType(AdminOverflowText),
          matching: find.byType(TextField),
        ),
        findsNothing,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
      // 组件内出现的可编辑文本仅为只读展示，不能用作密码或一次性交付输入。
      final editables = tester.widgetList<EditableText>(
        find.byType(EditableText),
      );
      expect(editables, isNotEmpty);
      expect(editables.every((widget) => widget.readOnly), isTrue);
    });
  });

  group('完整阅读浮层的长内容', () {
    Widget longTextPage(String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 160,
          child: AdminOverflowText(key: const Key('long-cell'), text: text),
        ),
      ],
    );

    testWidgets('浮层限制在工作区内且不覆盖当前焦点', (tester) async {
      final text = List<String>.filled(400, '长原文段落').join();
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        bindings: AdminPageBindings(
          goals: (context, state) => longTextPage(text),
        ),
      );

      await hoverOver(tester, find.byKey(const Key('long-cell')));
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);

      final workRect = tester.getRect(find.byType(AdminWorkArea));
      final overlayRect = tester.getRect(find.byType(AdminFullTextOverlay));
      expect(overlayRect.left, greaterThanOrEqualTo(workRect.left - 0.01));
      expect(overlayRect.top, greaterThanOrEqualTo(workRect.top - 0.01));
      expect(overlayRect.right, lessThanOrEqualTo(workRect.right + 0.01));
      expect(overlayRect.bottom, lessThanOrEqualTo(workRect.bottom + 0.01));

      final anchorRect = tester.getRect(find.byKey(const Key('long-cell')));
      expect(overlayRect.overlaps(anchorRect), isFalse);
    });

    testWidgets('长内容可在浮层内滚动到末尾', (tester) async {
      tester.view.physicalSize = const Size(800, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final text = List<String>.filled(400, '长原文段落').join();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 160,
                child: AdminOverflowText(
                  key: const Key('long-cell'),
                  text: text,
                ),
              ),
            ),
          ),
        ),
      );

      await hoverOver(tester, find.byKey(const Key('long-cell')));
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);

      // 全文字符不裁切：浮层内呈现完整原文。
      final overlayText = tester.widget<SelectableText>(
        find.descendant(
          of: find.byType(AdminFullTextOverlay),
          matching: find.byType(SelectableText),
        ),
      );
      expect(overlayText.data, text);

      expect(
        ownScrollViewIn(find.byType(AdminFullTextOverlay)),
        findsOneWidget,
      );
      final scrollable = ownScrollableIn(find.byType(AdminFullTextOverlay))
          .first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));

      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(position.pixels, moreOrLessEquals(position.maxScrollExtent));
    });
  });

  group('详情中的段落', () {
    testWidgets('不限制行数且可滚动读到末尾', (tester) async {
      final paragraph = List<String>.filled(60, '详情段落内容。').join();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: AdminScrollableText(
                  key: const Key('detail-paragraph'),
                  text: paragraph,
                  maxHeight: 120,
                ),
              ),
            ),
          ),
        ),
      );

      final text = tester.widget<SelectableText>(
        find.descendant(
          of: find.byKey(const Key('detail-paragraph')),
          matching: find.byType(SelectableText),
        ),
      );
      expect(text.data, paragraph);
      expect(text.maxLines, isNull);

      expect(
        ownScrollViewIn(find.byKey(const Key('detail-paragraph'))),
        findsOneWidget,
      );
      final scrollable = ownScrollableIn(
        find.byKey(const Key('detail-paragraph')),
      ).first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));

      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(position.pixels, moreOrLessEquals(position.maxScrollExtent));
    });

    testWidgets('无溢出时不强制可滚动', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                child: AdminScrollableText(
                  key: Key('short-paragraph'),
                  text: '一行就放得下。',
                  maxHeight: 120,
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        ownScrollViewIn(find.byKey(const Key('short-paragraph'))),
        findsNothing,
      );
      expect(find.text('一行就放得下。'), findsOneWidget);
    });
  });
}
