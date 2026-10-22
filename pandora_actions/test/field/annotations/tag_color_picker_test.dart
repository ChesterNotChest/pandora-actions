import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/annotations/tag_color_picker.dart';
import 'package:pandora_actions/field/features/annotations/tag_colors.dart';

import '../home/home_audit_support.dart';

void main() {
  Widget host(
    ValueChanged<String?> result, {
    Brightness brightness = Brightness.light,
    double scale = 1,
  }) => RepaintBoundary(
    key: homeAuditBoundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => result(
                await showTagColorPicker(
                  context,
                  initialHex: '#7299C4',
                  label: '产品研发',
                ),
              ),
              child: const Text('打开调色盘'),
            ),
          ),
        ),
      ),
    ),
  );
  Future<void> open(WidgetTester tester, ValueChanged<String?> result) async {
    await tester.pumpWidget(host(result));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开调色盘'));
    await tester.pumpAndSettle();
  }

  testWidgets('无推荐色卡，连续选色实时预览并确认，未确认前不写回', (tester) async {
    String? selected;
    await open(tester, (value) => selected = value);
    expect(find.text('推荐色卡'), findsNothing);
    expect(find.byType(Wrap), findsNothing);
    final area = find.byKey(const Key('tag-saturation-value'));
    await tester.tapAt(tester.getCenter(area));
    await tester.pump();
    final value = tester
        .widget<TextField>(find.byKey(const Key('tag-picker-hex')))
        .controller!
        .text;
    expect(selected, isNull);
    expect(value, isNot('#7299C4'));
    expect(
      find.descendant(
        of: find.byKey(const Key('tag-color-preview')),
        matching: find.text(value),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('使用颜色'));
    await tester.pumpAndSettle();
    expect(selected, value);
  });
  testWidgets('非法HEX禁用确认且保留合法预览，合法小写规范化', (tester) async {
    String? selected;
    await open(tester, (value) => selected = value);
    final field = find.byKey(const Key('tag-picker-hex'));
    await tester.ensureVisible(field);
    await tester.enterText(field, 'bad');
    await tester.pump();
    expect(find.text('请输入 #RRGGBB 格式的颜色'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '使用颜色'))
          .onPressed,
      isNull,
    );
    expect(find.text('#7299C4'), findsOneWidget);
    await tester.enterText(field, '#a1b2c3');
    await tester.pump();
    await tester.tap(find.text('使用颜色'));
    await tester.pumpAndSettle();
    expect(selected, '#A1B2C3');
  });
  testWidgets('调色盘按内容收起，HEX底部仅保留内容间距', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, (_) {});
    final picker = tester.getRect(find.byType(TagColorPicker));
    final hex = tester.getRect(find.byKey(const Key('tag-picker-hex')));
    expect(picker.height, lessThan(1200 * .9));
    expect(picker.bottom - hex.bottom, inInclusiveRange(20, 40));
    expect(find.text('使用颜色').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('取消和系统返回都不应用新颜色', (tester) async {
    var selected = 'unchanged';
    await open(tester, (value) => selected = value ?? 'unchanged');
    await tester.tapAt(
      tester.getCenter(find.byKey(const Key('tag-saturation-value'))),
    );
    await tester.pump();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(selected, 'unchanged');
    await tester.tap(find.text('打开调色盘'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(selected, 'unchanged');
  });
  testWidgets('键盘弹出后HEX与确认仍可操作', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    String? result;
    await open(tester, (value) => result = value);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('tag-picker-hex'));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(380));
    await tester.enterText(field, '#ABCDEF');
    await tester.tap(find.text('使用颜色'));
    await tester.pumpAndSettle();
    expect(result, '#ABCDEF');
    expect(tester.takeException(), isNull);
  });
  testWidgets('二维选色拖动、方向键和色相滑条可连续改色', (tester) async {
    await open(tester, (_) {});
    final area = find.byKey(const Key('tag-saturation-value'));
    await tester.ensureVisible(area);
    final rect = tester.getRect(area);
    await tester.tapAt(rect.center);
    await tester.pump();
    String hex() => tester
        .widget<TextField>(find.byKey(const Key('tag-picker-hex')))
        .controller!
        .text;
    final first = hex();
    expect(first, isNot('#7299C4'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(hex(), isNot(first));
    await tester.dragFrom(rect.center, const Offset(35, -25));
    await tester.pump();
    final dragged = hex();
    final hue = find.byKey(const Key('tag-hue-slider'));
    await tester.ensureVisible(hue);
    await tester.tapAt(tester.getTopLeft(hue) + const Offset(35, 24));
    await tester.pump();
    expect(hex(), isNot(dragged));
    expect(TagColors.parse(hex()), isNotNull);
  });
  for (final scenario in [
    (Brightness.light, 390.0, 1.0),
    (Brightness.dark, 390.0, 1.0),
    (Brightness.light, 320.0, 1.6),
  ]) {
    testWidgets('调色盘窄屏主题截图 ${scenario.$1.name} ${scenario.$2} ${scenario.$3}', (
      tester,
    ) async {
      tester.view.physicalSize = Size(scenario.$2, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(loadEmbeddedHomeFont);
      await tester.pumpWidget(
        host((_) {}, brightness: scenario.$1, scale: scenario.$3),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('打开调色盘'));
      await tester.pumpAndSettle();
      final output = Directory('../outputs/tag-palette-preview');
      await tester.runAsync(() => output.create(recursive: true));
      await captureHomeAuditPng(
        tester,
        'palette-${scenario.$1.name}-${scenario.$2.toInt()}-${scenario.$3}',
        outputDirectory: output,
      );
      final field = find.byKey(const Key('tag-picker-hex'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      expect(find.text('使用颜色').hitTestable(), findsOneWidget);
      await tester.enterText(field, '#FFCC88');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
