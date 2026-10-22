import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

/// 日期编辑改造的视觉与真实渲染证据。
///
/// 只写入 `.cache/ui-audit/followup-20261019/date-editors/`，不改既有 SVG。
/// 截图使用生产页面/组件、真实主题与内嵌字体；断言负责日期选择器真实打开、
/// 取消与确认后的字段内容和起止错误可见。

const Key _boundaryKey = Key('date-editor-audit-boundary');
bool _fontsLoaded = false;

Future<void> _loadFonts() async {
  if (_fontsLoaded) return;
  final ByteData noto = await rootBundle.load('assets/fonts/NotoSansSC-VF.ttf');
  final FontLoader notoLoader = FontLoader('NotoSansSC');
  notoLoader.addFont(Future<ByteData>.value(noto));
  await notoLoader.load();

  final ByteData icons = await rootBundle.load(
    'fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader iconLoader = FontLoader('MaterialIcons');
  iconLoader.addFont(Future<ByteData>.value(icons));
  await iconLoader.load();
  _fontsLoaded = true;
}

Directory _outputDirectory() {
  final Directory packageRoot = Directory.current;
  final Directory repoRoot = packageRoot.parent.path.endsWith('pandora-actions')
      ? packageRoot.parent
      : packageRoot;
  final Directory output = Directory(
    <String>[
      repoRoot.path,
      '.cache',
      'ui-audit',
      'followup-20261019',
      'date-editors',
    ].join(Platform.pathSeparator),
  );
  output.createSync(recursive: true);
  return output;
}

Future<void> _pump(
  WidgetTester tester, {
  required Widget home,
  Size viewport = const Size(390, 844),
  Brightness brightness = Brightness.light,
}) async {
  await _loadFonts();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(brightness),
      builder: (BuildContext context, Widget? child) => RepaintBoundary(
        key: _boundaryKey,
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  final String? path = await tester.runAsync<String>(() async {
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) throw StateError('无法编码日期编辑截图：$name');
    final File file = File(
      '${_outputDirectory().path}${Platform.pathSeparator}$name.png',
    );
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) throw StateError('日期编辑截图未完成：$name');
  debugPrint('DATE_EDITOR_CAPTURE $path');
}

Future<void> _cancelPicker(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text('取消'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('APP 新建任务日期字段与日期选择器截图', (WidgetTester tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(),
    );
    await _pump(
      tester,
      home: FieldTaskCreatePage(
        repository: repository,
        assigneeDirectory: FakeAssigneeDirectory(),
        onBack: () {},
        onCreated: (_) {},
        initialDate: DateTime.utc(2026, 9, 10),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('task-create-name')),
      '整理季度任务台账',
    );
    await tester.enterText(
      find.byKey(const Key('task-create-detail')),
      '核对起止日期、关联人与交付范围。',
    );
    await tester.pumpAndSettle();
    await _capture(tester, 'app-task-create-date-fields-390x844-light');

    final Finder start = find.byKey(const Key('task-create-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    final Finder picker = find.byType(DatePickerDialog);
    expect(picker, findsOneWidget);
    expect(
      find.descendant(of: picker, matching: find.text('2026年9月')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: picker, matching: find.text('取消')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: picker, matching: find.text('确定')),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('September 2026'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    await _capture(tester, 'app-task-create-date-picker-390x844-light');
    await _cancelPicker(tester);
    expect(find.text('2026.09.10 周四'), findsNWidgets(2));
  });

  testWidgets('APP 重提起止逆序字段错误截图', (WidgetTester tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.rejected),
    );
    await _pump(
      tester,
      home: TaskDetailBody(
        taskId: 't1',
        repository: repository,
        assigneeDirectory: FakeAssigneeDirectory(),
      ),
    );

    final Finder edit = find.text('修改并重新提交');
    await tester.scrollUntilVisible(
      edit,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();

    final Finder start = find.byKey(const Key('task-resubmit-start'));
    await tester.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await tester.pumpAndSettle();
    final Finder day20 = find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text('20'),
    );
    await tester.tap(day20);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('确定'),
      ),
    );
    await tester.pumpAndSettle();

    final Finder submit = find.text('提交');
    await tester.scrollUntilVisible(
      submit,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);

    final Finder deadline = find.byKey(const Key('task-resubmit-deadline'));
    await tester.ensureVisible(deadline);
    await tester.pumpAndSettle();
    await _capture(tester, 'app-task-resubmit-range-error-390x844-light');
  });

  testWidgets('APP 新建任务时间入口与中文时间选择器 390x844 浅/深色截图', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in <Brightness>[
      Brightness.light,
      Brightness.dark,
    ]) {
      final String scheme = brightness == Brightness.light ? 'light' : 'dark';
      await _pump(
        tester,
        brightness: brightness,
        home: FieldTaskCreatePage(
          repository: FakeTaskDetailRepository(view: buildView()),
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 9, 10, 14, 30),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('task-create-name')),
        '整理季度任务台账',
      );
      await tester.enterText(
        find.byKey(const Key('task-create-detail')),
        '核对开始与截止的日期和 24 小时时分。',
      );
      await tester.pumpAndSettle();

      expect(find.byType(PaperTimeField), findsNWidgets(2));
      expect(find.text('14:30'), findsOneWidget);
      expect(find.text('15:30'), findsOneWidget);
      await _capture(tester, 'app-task-create-time-fields-390x844-$scheme');

      final Finder startTime = find.byKey(const Key('task-create-start-time'));
      await tester.ensureVisible(startTime);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: startTime, matching: find.byType(TextField)),
      );
      await tester.pumpAndSettle();

      final Finder picker = find.byType(TimePickerDialog);
      expect(picker, findsOneWidget);
      expect(
        find.descendant(of: picker, matching: find.text('取消')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('确定')),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsNothing);
      expect(
        find.descendant(of: picker, matching: find.text('14')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('30')),
        findsOneWidget,
      );
      // 24 小时中文表盘：没有上午/下午或 AM/PM。
      expect(
        find.descendant(of: picker, matching: find.text('上午')),
        findsNothing,
      );
      expect(
        find.descendant(of: picker, matching: find.text('下午')),
        findsNothing,
      );
      expect(
        find.descendant(of: picker, matching: find.text('AM')),
        findsNothing,
      );
      expect(
        find.descendant(of: picker, matching: find.text('PM')),
        findsNothing,
      );
      // dialOnly：没有输入模式切换与自由文本字段，也不弹文本键盘。
      expect(
        find.descendant(of: picker, matching: find.byType(TextField)),
        findsNothing,
      );
      expect(tester.testTextInput.isVisible, isFalse);
      await _capture(tester, 'app-task-create-time-picker-390x844-$scheme');

      await tester.tap(find.descendant(of: picker, matching: find.text('取消')));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(find.text('14:30'), findsOneWidget);
    }
  });
}
