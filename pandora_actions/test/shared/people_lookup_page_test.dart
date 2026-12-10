import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui show ImageByteFormat, SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../support/avatar_test_support.dart';

import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

class DirectoryFake implements PeopleLookupRepository {
  final queries = <String>[];
  Future<List<PeopleLookupRow>> Function(String keyword)? search;
  List<PeopleLookupRow>? rootRows;
  List<PeopleLookupRow>? detailRows;
  bool fail = false;
  int invalidations = 0;
  @override
  void invalidate() {
    invalidations++;
  }

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    queries.add('${location.key}/$keyword');
    if (fail) throw StateError('failed');
    if (keyword.isNotEmpty && search != null) {
      return search!(keyword);
    }
    if (location.level == PeopleLookupLevel.root && rootRows != null) {
      return rootRows!;
    }
    if (location.level == PeopleLookupLevel.root) {
      return const [
        PeopleLookupRow.group(
          label: '研发部',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.department,
            id: 'd1',
            label: '研发部',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.department) {
      return const [
        PeopleLookupRow.group(
          label: '研发组',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.team,
            id: 't1',
            label: '研发组',
          ),
        ),
      ];
    }
    return detailRows ??
        [
          PeopleLookupRow.person(
            const LookupPerson(
              id: '1',
              name: '张三',
              username: 'zhangsan',
              position: '员工',
            ),
          ),
          PeopleLookupRow.person(
            const LookupPerson(
              id: '1',
              name: '张三',
              username: 'zhangsan',
              position: '员工',
            ),
          ),
          PeopleLookupRow.person(
            const LookupPerson(
              id: '2',
              name: '李四',
              username: 'lisi',
              position: '员工',
            ),
          ),
        ];
  }
}

class DirectMemberDirectoryFake extends DirectoryFake {
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    queries.add('${location.key}/$keyword');
    if (this.fail) throw StateError('failed');
    if (location.level == PeopleLookupLevel.root) {
      return const <PeopleLookupRow>[
        PeopleLookupRow.group(
          label: '研发部',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.department,
            id: 'd1',
            label: '研发部',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.department) {
      return const <PeopleLookupRow>[
        PeopleLookupRow.group(
          label: '部门全部人员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.departmentPeople,
            id: 'd1',
            label: '研发部 · 全部人员',
          ),
        ),
        PeopleLookupRow.group(
          label: '研发组',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.team,
            id: 't1',
            label: '研发组',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.departmentPeople) {
      return <PeopleLookupRow>[
        PeopleLookupRow.person(
          const LookupPerson(
            id: '101',
            name: '直属成员',
            username: 'direct',
            position: '员工',
          ),
        ),
        PeopleLookupRow.person(
          const LookupPerson(
            id: '202',
            name: '团队成员',
            username: 'team',
            position: '员工',
          ),
        ),
        PeopleLookupRow.person(
          const LookupPerson(
            id: '101',
            name: '直属成员',
            username: 'direct',
            position: '员工',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.team) {
      return <PeopleLookupRow>[
        PeopleLookupRow.person(
          const LookupPerson(
            id: '202',
            name: '团队成员',
            username: 'team',
            position: '员工',
          ),
        ),
      ];
    }
    return const <PeopleLookupRow>[];
  }
}

Future<void> pumpDirectory(
  WidgetTester tester,
  DirectoryFake repo, {
  PeopleLookupScope scope = PeopleLookupScope.directory,
  ValueChanged<LookupPerson>? onPersonTap,
  bool selectionMode = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: PeopleLookupPage(
        repository: repo,
        scope: scope,
        onPersonTap: onPersonTap,
        selectionMode: selectionMode,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openPersonLevel(WidgetTester tester) async {
  await tester.tap(find.text('研发部'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('研发组'));
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('../.cache/ui-review/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('NotoSansSC')
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  testWidgets('分组行不伪造头像', (tester) async {
    final avatars = FakeAvatarRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PeopleLookupPage(
          repository: _GroupingDirectory(),
          avatarRepository: avatars,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in ['部门节点', '团队节点', '其他人员']) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(ListTile),
      );
      expect(row, findsOneWidget);
      expect(tester.widget<ListTile>(row).leading, isNotNull);
      expect(
        find.descendant(of: row, matching: find.byType(UserAvatar)),
        findsNothing,
      );
    }
    expect(avatars.readCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deniedPeopleAreGrayAndDisabledWithoutDialog', (tester) async {
    final repo = DirectoryFake();
    repo.search = (_) async => [
      PeopleLookupRow.person(
        const LookupPerson(
          id: '7',
          name: 'Denied employee',
          username: 'denied',
          position: '员工',
          canViewBusiness: false,
        ),
      ),
      PeopleLookupRow.person(
        const LookupPerson(
          id: '8',
          name: 'Allowed employee',
          username: 'allowed',
          position: '员工',
        ),
      ),
    ];
    final tapped = <LookupPerson>[];
    await pumpDirectory(tester, repo, onPersonTap: tapped.add);
    await tester.enterText(find.byType(TextField), 'employee');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    final denied = find.byKey(const ValueKey('people-lookup-person:7'));
    final allowed = find.byKey(const ValueKey('people-lookup-person:8'));
    expect(tester.widget<ListTile>(denied).onTap, isNull);
    expect(tester.widget<ListTile>(allowed).onTap, isNotNull);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.text('无权限'), findsNothing);
    expect(
      tester.widget<Text>(find.text('Denied employee')).style!.color,
      const Color(0xFF757575),
    );
    await tester.tap(denied);
    await tester.pumpAndSettle();
    expect(tapped, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(allowed);
    await tester.pumpAndSettle();
    expect(tapped.single.id, '8');
  });

  testWidgets('departmentDirectMembersRemainVisible', (tester) async {
    final DirectMemberDirectoryFake repo = DirectMemberDirectoryFake();
    await pumpDirectory(tester, repo);

    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('部门全部人员'));
    await tester.pumpAndSettle();

    expect(find.text('直属成员'), findsOneWidget);
    expect(find.text('团队成员'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(2));

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('研发组'));
    await tester.pumpAndSettle();
    expect(find.text('团队成员'), findsOneWidget);
    expect(find.text('直属成员'), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
  });

  testWidgets('逐级进入返回、限定候选去重、最底层点击人员不执行操作', (tester) async {
    final repo = DirectoryFake();
    await pumpDirectory(
      tester,
      repo,
      scope: const PeopleLookupScope(key: 'limited', allowedPersonIds: {'1'}),
    );
    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('研发组'));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('李四'), findsNothing);
    final requests = repo.queries.length;
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(repo.queries.length, requests);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('研发组'), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('研发部'), findsOneWidget);
  });

  testWidgets('人员路径为纯文字链接并保留选择与焦点语义', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repo = DirectoryFake();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: PeopleLookupPage(
            repository: repo,
            selectionMode: true,
            initialSelected: const [
              LookupPerson(
                id: '1',
                name: '张三',
                username: 'zhangsan',
                position: '员工',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openPersonLevel(tester);

    final rootPath = find.byKey(const ValueKey('people-path-0'));
    final departmentPath = find.byKey(const ValueKey('people-path-1'));
    final teamPath = find.byKey(const ValueKey('people-path-2'));
    expect(rootPath, findsOneWidget);
    expect(departmentPath, findsOneWidget);
    expect(teamPath, findsOneWidget);
    expect(find.text('已选 1 人'), findsOneWidget);
    expect(find.byKey(const ValueKey('people-selected-1')), findsOneWidget);

    // 路径项本身不得再套用任何 Material/Paper 按钮或表面装饰。
    for (final path in [rootPath, departmentPath, teamPath]) {
      expect(
        find.descendant(
          of: path,
          matching: find.byWidgetPredicate(
            (widget) => widget is ButtonStyleButton || widget is PaperButton,
          ),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: path, matching: find.byType(Material)),
        findsNothing,
      );
      expect(
        find.descendant(of: path, matching: find.byType(DecoratedBox)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: path,
          matching: find.byType(FocusableActionDetector),
        ),
        findsOneWidget,
      );
    }
    final rootLabel = tester.widget<Text>(
      find.descendant(of: rootPath, matching: find.text('人员查找')),
    );
    expect(rootLabel.style?.backgroundColor, isNull);
    expect(rootLabel.style?.shadows ?? const <Shadow>[], isEmpty);

    final ancestorSemantics = tester
        .getSemantics(find.bySemanticsLabel('返回研发部'))
        .getSemanticsData();
    expect(ancestorSemantics.flagsCollection.isButton, isTrue);
    expect(ancestorSemantics.hasAction(ui.SemanticsAction.tap), isTrue);
    final currentSemantics = tester
        .getSemantics(find.bySemanticsLabel('研发组，当前层级'))
        .getSemanticsData();
    expect(currentSemantics.flagsCollection.isSelected, ui.Tristate.isTrue);
    expect(currentSemantics.flagsCollection.isButton, isFalse);
    expect(currentSemantics.hasAction(ui.SemanticsAction.tap), isFalse);

    await capture(tester, key, 'people-lookup-breadcrumb');

    final departmentFocus = Focus.of(
      tester.element(
        find.descendant(of: departmentPath, matching: find.text('研发部')),
      ),
    );
    departmentFocus.requestFocus();
    await tester.pumpAndSettle();
    expect(departmentFocus.hasFocus, isTrue);
    final focusedSemantics = tester
        .getSemantics(find.bySemanticsLabel('返回研发部'))
        .getSemanticsData();
    expect(focusedSemantics.flagsCollection.isFocused, ui.Tristate.isTrue);
    expect(
      tester
          .widget<Text>(
            find.descendant(of: departmentPath, matching: find.text('研发部')),
          )
          .style
          ?.decoration,
      TextDecoration.underline,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('people-path-2')), findsNothing);
    expect(find.byKey(const ValueKey('people-path-1')), findsOneWidget);
    expect(find.text('已选 1 人'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('研发部，当前层级'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      ui.Tristate.isTrue,
    );
    expect(repo.queries.last, 'department:d1/');
    semantics.dispose();
  });

  testWidgets('withoutOnPersonTapPersonRowsRemainReadOnlyNoFakeSemantics', (
    tester,
  ) async {
    final repo = DirectoryFake();
    await pumpDirectory(tester, repo);
    await openPersonLevel(tester);
    final Finder row = find.ancestor(
      of: find.text('张三'),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(row).onTap, isNull);
    expect(find.byTooltip('查看人员'), findsNothing);
    final int requests = repo.queries.length;
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(repo.queries.length, requests);
    // 部门/团队逐级导航仍正常。
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('研发组'), findsOneWidget);
  });

  testWidgets('withoutCallbackPersonRowsHaveNoFakeTargetEntry', (tester) async {
    final repo = DirectoryFake();
    await pumpDirectory(tester, repo);
    await openPersonLevel(tester);
    final Finder row = find.ancestor(
      of: find.text('张三'),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(row).onTap, isNull);
    expect(find.byTooltip('打开员工视图'), findsNothing);
  });

  testWidgets('onPersonTapFiresOnceWithLookupPerson', (tester) async {
    final repo = DirectoryFake();
    final List<LookupPerson> tapped = <LookupPerson>[];
    await pumpDirectory(tester, repo, onPersonTap: tapped.add);
    await openPersonLevel(tester);
    final int requests = repo.queries.length;

    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(tapped, hasLength(1));
    expect(tapped.single.id, '1');
    expect(tapped.single.name, '张三');
    expect(tapped.single.username, 'zhangsan');
    expect(tapped.single.position, '员工');
    // 不弹选择结果、不提交组织变更，查找仍留在原层级。
    expect(repo.queries.length, requests);
    expect(find.text('张三'), findsOneWidget);
  });

  testWidgets('allowedPersonIdsOnlyNarrowsCandidatesNotAuthorizes', (
    tester,
  ) async {
    final repo = DirectoryFake();
    final List<LookupPerson> tapped = <LookupPerson>[];
    await pumpDirectory(
      tester,
      repo,
      scope: const PeopleLookupScope(key: 'limited', allowedPersonIds: {'1'}),
      onPersonTap: tapped.add,
    );
    await openPersonLevel(tester);
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('李四'), findsNothing);
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    // 回调只拿到人员摘要，不携带任何授权结论；目标数据仍由服务端授权。
    expect(tapped.single.id, '1');
  });

  testWidgets('迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试', (tester) async {
    final repo = DirectoryFake();
    final pending = Completer<List<PeopleLookupRow>>();
    repo.search = (keyword) => keyword == 'old'
        ? pending.future
        : Future.value([
            PeopleLookupRow.person(
              const LookupPerson(
                id: '2',
                name: '新结果',
                username: 'new',
                position: '员工',
              ),
            ),
          ]);
    await pumpDirectory(tester, repo);
    await tester.enterText(find.byType(TextField), 'old');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'new');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    pending.complete([
      PeopleLookupRow.person(
        const LookupPerson(
          id: '1',
          name: '旧结果',
          username: 'old',
          position: '员工',
        ),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    expect(find.text('旧结果'), findsNothing);
    repo.fail = true;
    await tester.enterText(find.byType(TextField), 'failed');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('人员信息读取失败，请重试。'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('受限部门灰显但仍可进入且不额外探测', (tester) async {
    final DirectoryFake repo = DirectoryFake()
      ..rootRows = [
        PeopleLookupRow.group(
          label: '受限部门',
          restrictedBusiness: true,
          destination: const PeopleLookupLocation(
            level: PeopleLookupLevel.department,
            id: 'd1',
            label: '受限部门',
          ),
        ),
      ]
      ..detailRows = [
        PeopleLookupRow.person(
          const LookupPerson(
            id: '7',
            name: '无权人员',
            username: 'denied',
            position: '员工',
            canViewBusiness: false,
          ),
        ),
        PeopleLookupRow.person(
          const LookupPerson(
            id: '8',
            name: '可查看人员',
            username: 'allowed',
            position: '员工',
          ),
        ),
      ];
    final tapped = <LookupPerson>[];
    await pumpDirectory(tester, repo, onPersonTap: tapped.add);

    final Material material = tester.widget<Material>(
      find
          .ancestor(of: find.text('受限部门'), matching: find.byType(Material))
          .first,
    );
    expect(material.color, const Color(0xFFF0F0F0));
    final Text title = tester.widget<Text>(find.text('受限部门'));
    expect(title.style?.color, const Color(0xFF757575));
    final ListTile tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.onTap, isNotNull);

    await tester.tap(find.text('受限部门'));
    await tester.pumpAndSettle();
    expect(repo.queries, contains('department:d1/'));
    expect(repo.queries.any((query) => query.contains('tasks')), isFalse);
    expect(repo.queries.any((query) => query.contains('journals')), isFalse);

    // 进入灰部门的人员层后，无权人员仍不可点、灰显且不触发员工视图。
    await tester.tap(find.text('研发组'));
    await tester.pumpAndSettle();
    final Finder denied = find.byKey(
      const ValueKey<String>('people-lookup-person:7'),
    );
    expect(tester.widget<ListTile>(denied).onTap, isNull);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.text('无权限'), findsNothing);
    expect(
      tester.widget<Text>(find.text('无权人员')).style?.color,
      const Color(0xFF757575),
    );
    final int beforeDeniedTap = repo.queries.length;
    await tester.tap(denied);
    await tester.pumpAndSettle();
    expect(tapped, isEmpty, reason: '无权人员不能打开员工视图');
    expect(repo.queries.length, beforeDeniedTap);

    // 选人模式只收窄候选，不因部门业务提示禁用组行或灰度。
    await pumpDirectory(tester, repo, selectionMode: true);
    final Material selectedMaterial = tester.widget<Material>(
      find
          .ancestor(of: find.text('受限部门'), matching: find.byType(Material))
          .first,
    );
    expect(selectedMaterial.color, isNot(const Color(0xFFF0F0F0)));
    final ListTile selectedGroup = tester.widget<ListTile>(
      find.byType(ListTile).first,
    );
    expect(selectedGroup.onTap, isNotNull);
    final int beforeSelectionTap = repo.queries.length;
    await tester.tap(find.text('受限部门'));
    await tester.pumpAndSettle();
    expect(repo.queries.length, beforeSelectionTap + 1);
    expect(repo.queries.last, 'department:d1/');
  });
}

class _GroupingDirectory extends DirectoryFake {
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async => [
    for (final entry in {
      PeopleLookupLevel.department: '部门节点',
      PeopleLookupLevel.team: '团队节点',
      PeopleLookupLevel.other: '其他人员',
    }.entries)
      PeopleLookupRow.group(
        label: entry.value,
        destination: PeopleLookupLocation(
          level: entry.key,
          id: entry.key.name,
          label: entry.value,
        ),
      ),
  ];
}
