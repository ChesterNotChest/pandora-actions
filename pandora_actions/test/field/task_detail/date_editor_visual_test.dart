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

/// 紧凑整合日期时间弹窗的视觉与真实渲染证据。
///
/// 截图只写入 `.cache/compact-picker-screenshots/`，使用生产页面、真实主题与
/// 内嵌字体；同文件保留一般编辑/重提复用整合日期时间选择器的回归截图。

const Key _boundaryKey = Key('compact-picker-audit-boundary');
const Key _pickerKey = Key('paper-date-time-picker');
const Key _hourWheelKey = Key('paper-date-time-picker-hour');
const Key _minuteWheelKey = Key('paper-date-time-picker-minute');
const Key _yearToggleKey = Key('paper-date-time-picker-year-toggle');
const Key _yearPickerKey = Key('paper-date-time-picker-year-picker');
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
  // 测试总在 `pandora_actions/` 下运行；截图统一落到 worktree 根的 `.cache/`。
  final Directory repoRoot = packageRoot.parent;
  final Directory output = Directory(
    <String>[
      repoRoot.path,
      '.cache',
      'compact-picker-screenshots',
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
  double textScale = 1,
}) async {
  await _loadFonts();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(brightness),
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: RepaintBoundary(
            key: _boundaryKey,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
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
    if (data == null) throw StateError('无法编码紧凑选择器截图：$name');
    final File file = File(
      '${_outputDirectory().path}${Platform.pathSeparator}$name.png',
    );
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) throw StateError('紧凑选择器截图未完成：$name');
  debugPrint('COMPACT_PICKER_CAPTURE $path');
}

Future<void> _openStartPicker(WidgetTester tester) async {
  final Finder start = find.byKey(const Key('task-create-start'));
  await tester.ensureVisible(start);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: start, matching: find.byType(TextField)),
  );
  await tester.pumpAndSettle();
  expect(find.byKey(_pickerKey), findsOneWidget);
}

Future<void> _cancelCompactPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('paper-date-time-picker-cancel')));
  await tester.pumpAndSettle();
  expect(find.byKey(_pickerKey), findsNothing);
}

void main() {
  testWidgets('APP 新建任务整合日期时间弹窗 390x844 浅/深色截图', (WidgetTester tester) async {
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

      expect(find.byType(PaperDateTimeField), findsNWidgets(2));
      expect(find.text('2026.09.10 周四 14:30'), findsOneWidget);
      expect(find.text('2026.09.10 周四 15:30'), findsOneWidget);
      await _capture(tester, 'app-task-create-datetime-fields-390x844-$scheme');

      await _openStartPicker(tester);
      final Finder picker = find.byKey(_pickerKey);
      expect(
        find.descendant(of: picker, matching: find.text('开始日期与时间')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('9月10日周四')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('14:30')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('2026年9月')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('小时')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker, matching: find.text('分钟')),
        findsOneWidget,
      );
      expect(tester.getSize(find.byKey(_hourWheelKey)).height, 50);
      expect(tester.getSize(find.byKey(_minuteWheelKey)).height, 50);
      expect(
        find.descendant(of: picker, matching: find.byType(TextField)),
        findsNothing,
      );
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.byType(TimePickerDialog), findsNothing);
      expect(
        find.descendant(of: picker, matching: find.text('上午')),
        findsNothing,
      );
      expect(
        find.descendant(of: picker, matching: find.text('下午')),
        findsNothing,
      );
      expect(tester.testTextInput.isVisible, isFalse);
      await _capture(tester, 'app-task-create-datetime-picker-390x844-$scheme');

      // 月份标题内的年份直选与日历同弹窗切换，双轮、取消、确定保持原位。
      await tester.tap(find.byKey(_yearToggleKey));
      await tester.pumpAndSettle();
      expect(find.byKey(_yearPickerKey), findsOneWidget);
      expect(find.text('2026年9月'), findsOneWidget);
      expect(tester.getSize(find.byKey(_hourWheelKey)).height, 50);
      expect(tester.getSize(find.byKey(_minuteWheelKey)).height, 50);
      await _capture(
        tester,
        'app-task-create-datetime-year-picker-390x844-$scheme',
      );

      await _cancelCompactPicker(tester);
      expect(find.text('2026.09.10 周四 14:30'), findsOneWidget);
    }
  });

  testWidgets('APP 六周月份 1.3 倍字号仍保留确定按钮与 50px 双轮截图', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      textScale: 1.3,
      home: FieldTaskCreatePage(
        repository: FakeTaskDetailRepository(view: buildView()),
        assigneeDirectory: FakeAssigneeDirectory(),
        onBack: () {},
        onCreated: (_) {},
        initialDate: DateTime.utc(2026, 8, 10, 14, 30),
      ),
    );
    await _openStartPicker(tester);

    expect(find.text('2026年8月'), findsOneWidget);
    expect(
      find.byKey(const Key('paper-date-time-picker-day-2026-08-31')),
      findsOneWidget,
    );
    expect(tester.getSize(find.byKey(_hourWheelKey)).height, 50);
    expect(tester.getSize(find.byKey(_minuteWheelKey)).height, 50);
    final Rect confirm = tester.getRect(
      find.byKey(const Key('paper-date-time-picker-confirm')),
    );
    expect(confirm.top, greaterThanOrEqualTo(0));
    expect(confirm.bottom, lessThanOrEqualTo(844));
    expect(tester.takeException(), isNull);
    await _capture(
      tester,
      'app-task-create-datetime-picker-six-week-390x844-light-13x',
    );
    await _cancelCompactPicker(tester);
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

    // 一般编辑/重提复用创建时的整合日期时间弹窗。
    expect(find.byType(PaperDateTimeField), findsNWidgets(2));

    final Finder start = find.byKey(const Key('task-resubmit-start'));
    await tester.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await tester.pumpAndSettle();
    final Finder day20 = find.descendant(
      of: find.byKey(_pickerKey),
      matching: find.byKey(const Key('paper-date-time-picker-day-2026-09-20')),
    );
    await tester.tap(day20);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byKey(_pickerKey), matching: find.text('确定')),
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

  testWidgets('APP 新建任务标签入口与选中效果 390x844 浅色截图', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      home: FieldTaskCreatePage(
        repository: FakeTaskDetailRepository(view: buildView()),
        assigneeDirectory: FakeAssigneeDirectory(),
        tagRepository: FakeAnnotationRepository(),
        onBack: () {},
        onCreated: (_) {},
        initialDate: DateTime.utc(2026, 9, 10, 14, 30),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('task-create-name')),
      '整理季度任务台账',
    );
    await tester.pumpAndSettle();

    final Finder tags = find.byKey(const Key('task-create-tags'));
    await tester.ensureVisible(tags);
    await tester.pumpAndSettle();
    expect(find.text('标签'), findsOneWidget);
    expect(find.text('未选择标签'), findsOneWidget);
    await _capture(tester, 'app-task-create-tags-entry-390x844-light');

    await tester.tap(find.byKey(const Key('task-create-tags-choose')));
    await tester.pumpAndSettle();
    expect(find.text('选择标签'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('task-create-tag-choice-1')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('task-create-tag-choice-2')),
    );
    await tester.pumpAndSettle();
    await _capture(tester, 'app-task-create-tags-picker-390x844-light');

    await tester.tap(find.byKey(const Key('task-create-tags-confirm')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(tags);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-2')),
      findsOneWidget,
    );
    await _capture(tester, 'app-task-create-tags-selected-390x844-light');
  });
}
