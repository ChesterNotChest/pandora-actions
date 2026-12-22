import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_field_grid.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'support/fake_personnel_repository.dart';

void main() {
  for (final width in [1200.0, 960.0, 800.0]) {
    testWidgets('双栏在 $width 宽度和两倍字级可构建', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = FakePersonnelRepository(
        records: [testPersonnel(id: 'a', name: '张三', phone: '13800138000')],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 800),
              textScaler: const TextScaler.linear(2),
            ),
            child: Scaffold(
              body: AdminPersonnelPage(
                repository: repository,
                viewer: adminViewer,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(repository.calls, contains('load(a)'));
    });

    testWidgets('根人员在 $width 宽两倍字级下同一行', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = FakePersonnelRepository(
        records: [
          testPersonnel(
            id: 'admin',
            name: '管理员甲',
            position: PositionName.admin,
          ),
          testPersonnel(
            id: 'founder',
            name: '创始人甲',
            position: PositionName.founder,
          ),
          testPersonnel(id: 'a', name: '张三'),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 800),
              textScaler: const TextScaler.linear(2),
            ),
            child: Scaffold(
              body: AdminPersonnelPage(
                repository: repository,
                viewer: adminViewer,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final roots = find.byType(ActionChip);
      expect(roots, findsNWidgets(2));
      expect(
        tester.getTopLeft(roots.first).dy,
        tester.getTopLeft(roots.last).dy,
      );
      final search = tester.getCenter(
        find.byKey(const Key('personnel-search')),
      );
      final create = tester.getCenter(
        find.byKey(const Key('personnel-create')),
      );
      expect((search.dy - create.dy).abs(), lessThan(2));
      expect(find.text('查看'), findsNothing);
      expect(find.text('MBTI ↕'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('窄窗口返回列表保留搜索条件与人员选择', (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('personnel-search')), '张三');
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-search')),
        matching: find.text('搜索姓名、登录名或电话'),
      ),
      findsOneWidget,
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personnel-row-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personnel-back-to-list')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PaperTextField>(find.byKey(const Key('personnel-search')))
          .controller!
          .text,
      '张三',
    );
    expect(find.byKey(const Key('personnel-row-a')), findsOneWidget);
    await tester.tap(find.byKey(const Key('personnel-row-a')));
    await tester.pumpAndSettle();
    expect(find.text('编辑资料'), findsOneWidget);
  });

  testWidgets('缩放窗口后原位编辑草稿仍在', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张五',
    );
    tester.view.physicalSize = const Size(700, 800);
    await tester.pumpAndSettle();
    if (find.byKey(const Key('personnel-back-to-list')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('personnel-row-a')));
      await tester.pumpAndSettle();
    }
    expect(find.text('张五'), findsOneWidget);
    expect(repository.updateCallCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄工作区列表和详情切换并保护未保存资料', (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('personnel-narrow-workspace')), findsOneWidget);
    expect(find.byKey(const Key('personnel-back-to-list')), findsNothing);
    await tester.tap(find.byKey(const Key('personnel-row-a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('personnel-back-to-list')), findsOneWidget);
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张五',
    );
    await tester.tap(find.byKey(const Key('personnel-back-to-list')));
    await tester.pumpAndSettle();
    expect(find.text('尚有未保存的资料'), findsOneWidget);
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(find.text('张五'), findsOneWidget);
    await tester.tap(find.byKey(const Key('personnel-back-to-list')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃修改'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('personnel-row-a')), findsOneWidget);
    expect(repository.updateCallCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('800宽两倍字级编辑与字段错误可见', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 900),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: AdminPersonnelPage(
              repository: repository,
              viewer: adminViewer,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personnel-row-a')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('编辑资料'));
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('personnel-inline-name'));
    await tester.ensureVisible(field);
    await tester.enterText(field, '张' * 33);
    final email = find.byKey(const Key('personnel-inline-email'));
    final phone = find.byKey(const Key('personnel-inline-phone'));
    await tester.ensureVisible(email);
    await tester.enterText(email, '${'a' * 125}@example.com');
    await tester.ensureVisible(phone);
    await tester.enterText(phone, '123');
    await tester.ensureVisible(find.text('保存'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.textContaining('32'), findsWidgets);
    final emailRow = find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == '邮箱',
    );
    final phoneRow = find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == '电话',
    );
    expect(
      find.descendant(of: emailRow, matching: find.text('邮箱最多 128 个字符。')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: phoneRow, matching: find.text('请填写 11 位中国大陆手机号。')),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('请填写 11 位中国大陆手机号。'));
    await tester.pumpAndSettle();
    expect(repository.updateCallCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('资料读态与编辑态值列保持对齐', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rows = <String, String>{
      '姓名': 'name',
      '身份证号': 'idCard',
      '邮箱': 'email',
      '电话': 'phone',
    };
    Finder rowFor(String label) => find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == label,
    );
    final readPositions = <String, Offset>{};
    final readRowYs = <String, double>{};
    for (final label in rows.keys) {
      final value = find.descendant(
        of: rowFor(label),
        matching: find.byType(AdminOverflowText),
      );
      readPositions[label] = tester.getTopLeft(value);
      readRowYs[label] = tester.getTopLeft(rowFor(label)).dy;
    }
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    for (final entry in rows.entries) {
      final field = find.byKey(Key('personnel-inline-${entry.value}'));
      expect(
        tester.getTopLeft(field).dx,
        closeTo(readPositions[entry.key]!.dx, 0.1),
      );
      expect(
        tester.getTopLeft(rowFor(entry.key)).dy -
            tester.getTopLeft(rowFor('姓名')).dy,
        closeTo(readRowYs[entry.key]! - readRowYs['姓名']!, 0.1),
      );
      expect(
        find.descendant(of: rowFor(entry.key), matching: find.text(entry.key)),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('切人前可取消或放弃草稿，右栏原位编辑', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'a', name: '张三', phone: '13800138000'),
        testPersonnel(id: 'b', name: '李四', phone: '13800138001'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.calls, contains('load(a)'));
    expect(find.text('编辑资料'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('编辑资料')).dy,
      lessThan(tester.getTopLeft(find.text('身份证号')).dy),
    );
    expect(
      tester.getTopLeft(find.text('重置密码')).dy,
      lessThan(tester.getTopLeft(find.text('身份证号')).dy),
    );
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张五',
    );
    await tester.tap(find.text('李四').first);
    await tester.pumpAndSettle();
    expect(find.text('尚有未保存的资料'), findsOneWidget);
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(repository.calls, isNot(contains('load(b)')));
    expect(find.text('张五'), findsOneWidget);
    await tester.tap(find.text('李四').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃修改'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('load(b)'));
    expect(repository.updateCallCount, 0);
  });

  testWidgets('原位保存提交资料并保留详情', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三', phone: '13800138000')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张五',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.lastUpdateUserId, 'a');
    expect(repository.lastUpdateDraft?.name, '张五');
    expect(find.text('资料已保存。'), findsOneWidget);
    expect(find.byKey(const Key('personnel-inline-name')), findsNothing);
  });

  testWidgets('原位编辑非法输入显示字段错误且不发送更新', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三', phone: '13800138000')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张' * 33,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.updateCallCount, 0);
    expect(find.textContaining('32'), findsWidgets);
    expect(find.byKey(const Key('personnel-inline-name')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张三',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-inline-phone')),
      '123',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.updateCallCount, 0);
    expect(find.textContaining('11 位'), findsWidgets);
    await tester.enterText(
      find.byKey(const Key('personnel-inline-phone')),
      '13800138000',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-inline-email')),
      '${'a' * 120}@example.com',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.updateCallCount, 0);
    expect(find.textContaining('128'), findsWidgets);
  });

  testWidgets('搜索超限时显示错误并保持已生效查询', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final calls = repository.listCallCount;
    await tester.enterText(
      find.byKey(const Key('personnel-search')),
      '字' * 129,
    );
    await tester.tap(find.byTooltip('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('最多 128 个字符'), findsOneWidget);
    expect(repository.listCallCount, calls);
    expect(repository.listQueries.last.keyword, isEmpty);
  });

  testWidgets('切人后旧详情的迟到响应不能覆盖当前人员', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final delayed = Completer<void>();
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'a', name: '张三'),
        testPersonnel(id: 'b', name: '李四'),
      ],
    )..detailGates['a'] = delayed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('personnel-row-b')));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('load(b)'));
    delayed.complete();
    await tester.pumpAndSettle();
    expect(find.text('李四'), findsWidgets);
    expect(find.text('正在加载人员资料'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('键盘 Enter 与空格选择人员行', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'a', name: '张三'),
        testPersonnel(id: 'b', name: '李四'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AdminPersonnelPage(repository: repository, viewer: adminViewer),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> focusRow(String id) async {
      final material = find
          .descendant(
            of: find.byKey(Key('personnel-row-$id')),
            matching: find.byType(Material),
          )
          .first;
      Focus.of(tester.element(material)).requestFocus();
      await tester.pump();
    }

    await focusRow('b');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('load(b)'));
    await focusRow('a');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(repository.calls.where((call) => call == 'load(a)').length, 2);
  });

  testWidgets('窄窗两倍字级可到达右栏并一次性交付密码', (tester) async {
    tester.view.physicalSize = const Size(800, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [testPersonnel(id: 'a', name: '张三')],
    )..generatedPassword = 'OneTime#123';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 800),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: AdminPersonnelPage(
              repository: repository,
              viewer: adminViewer,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personnel-row-a')));
    await tester.pumpAndSettle();
    // 两倍字级下右栏动作区更高（含合同入口）：先滚动到重置密码再交互。
    await tester.ensureVisible(find.text('重置密码'));
    await tester.pumpAndSettle();
    expect(find.text('重置密码').hitTestable(), findsOneWidget);
    await tester.tap(find.text('重置密码'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('重置密码').last);
    await tester.pumpAndSettle();
    expect(repository.resetCallCount, 1);
    expect(find.byType(SelectableText), findsWidgets);
    expect(find.text('我已交付，关闭'), findsOneWidget);
    await tester.tap(find.text('我已交付，关闭'));
    await tester.pumpAndSettle();
    expect(find.text('OneTime#123'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('合同扩展入口仅在注入实现并获权限时出现，返回保留当前人员', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'a', name: '张三'),
        testPersonnel(id: 'root', name: '管理员甲', position: PositionName.admin),
      ],
    );
    Widget page(PersonnelOperator viewer) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: AdminPersonnelPage(
          repository: repository,
          viewer: viewer,
          contractsPaneBuilder: (context, userId, onBack) => Column(
            children: [
              Text('合同测试实现 $userId'),
              TextButton(onPressed: onBack, child: const Text('返回资料')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(adminViewer));
    await tester.pumpAndSettle();
    await tester.tap(find.text('管理合同'));
    await tester.pumpAndSettle();
    expect(find.text('合同测试实现 a'), findsOneWidget);
    await tester.tap(find.text('返回资料'));
    await tester.pumpAndSettle();
    expect(find.text('编辑资料'), findsOneWidget);
    // 注入实现也必须按目标人员职位隐藏管理员/创始人的合同入口。
    await tester.tap(find.text('管理员甲 · 管理员'));
    await tester.pumpAndSettle();
    expect(find.text('编辑资料'), findsOneWidget);
    expect(find.text('管理合同'), findsNothing);
    expect(find.text('合同测试实现 root'), findsNothing);
    await tester.pumpWidget(page(headViewer));
    await tester.pumpAndSettle();
    expect(find.text('管理合同'), findsNothing);
  });
}
