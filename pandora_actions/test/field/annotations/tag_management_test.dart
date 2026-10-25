import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/tag_management_page.dart';

import '../../core/auth/fakes.dart';
import 'annotation_sections_test.dart' show FakeAnnotations;

class _ManagedAnnotations extends FakeAnnotations {
  List<TagLabel> definitions = const [TagLabel(1, '已有标签', '#112233')];
  bool failSave = false;
  Completer<void>? saveGate;
  int saveCalls = 0;
  int deletes = 0;
  final reads = <int>[];
  Future<AnnotationPage<TagLabel>> Function(int page, int call)? readHook;
  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async {
    reads.add(page);
    return readHook == null
        ? AnnotationPage(definitions, true)
        : await readHook!(page, reads.length);
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) async {
    saveCalls++;
    final Completer<void>? gate = saveGate;
    if (gate != null) await gate.future;
    if (failSave) throw AppFailure.network();
    final saved = TagLabel(id ?? 2, name, hex);
    definitions = [...definitions.where((t) => t.id != saved.id), saved];
    return saved;
  }

  @override
  Future<void> deleteTag(int id) async {
    deletes++;
    definitions = definitions.where((t) => t.id != id).toList();
  }
}

void main() {
  Future<void> choose(WidgetTester tester, String hex) async {
    await tester.tap(find.byKey(ValueKey('tag-color-${hex.toUpperCase()}')));
    await tester.pumpAndSettle();
  }

  Widget host(_ManagedAnnotations repo, String role) => MaterialApp(
    home: FieldPageDependenciesScope(
      dependencies: FieldPageDependencies(
        session: AuthSession(
          endpoint: ClientEndpoint.field,
          token: 'test',
          issuedAt: DateTime.utc(2026),
          user: SessionUser(
            id: '1',
            username: 'me',
            displayName: '本人',
            positionName: role,
          ),
        ),
      ),
      child: TagManagementPage(repository: repo),
    ),
  );

  /// 与「我的」页相同：从作用域内的按钮打开根 Navigator 原生路由。
  Widget launchHost(String role) => MaterialApp(
    home: FieldPageDependenciesScope(
      dependencies: FieldPageDependencies(
        session: AuthSession(
          endpoint: ClientEndpoint.field,
          token: 'test',
          issuedAt: DateTime.utc(2026),
          user: SessionUser(
            id: '1',
            username: 'me',
            displayName: '本人',
            positionName: role,
          ),
        ),
      ),
      child: Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => openTagManagement(context),
          child: const Text('打开标签管理'),
        ),
      ),
    ),
  );

  /// 真实会话控制器 + 根 Navigator：用于验证退出/换账号时旧 route 的边界。
  Widget rootApp(RuntimeHandle handle) => RuntimeScope(
    handle: handle,
    child: MaterialApp(
      home: ListenableBuilder(
        listenable: handle.session,
        builder: (BuildContext context, _) => FieldPageDependenciesScope(
          dependencies: FieldPageDependencies.fromRuntime(
            sessionController: handle.session,
          ),
          child: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => openTagManagement(context),
              child: const Text('打开标签管理'),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('创始人在App从十二色创建标签并编辑', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '新标签');
    expect(find.byType(Slider), findsNothing);
    await choose(tester, '#D86A6A');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(repo.definitions.last.hex, '#D86A6A');
    expect(find.text('新标签'), findsOneWidget);
    await tester.tap(find.text('新标签'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      '新标签',
    );
    await choose(tester, '#648BC4');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repo.definitions.last.hex, '#648BC4');
  });
  testWidgets('非创始人禁止管理，职位变化后立即收起动作', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    expect(find.text('新建标签'), findsOneWidget);
    await tester.pumpWidget(host(repo, '管理员'));
    await tester.pumpAndSettle();
    expect(find.text('新建标签'), findsNothing);
    expect(find.text('当前账号不能管理标签。'), findsOneWidget);
    expect(repo.deletes, 0);
  });
  testWidgets('保存失败保留表单和颜色，删除必须确认影响', (tester) async {
    final repo = _ManagedAnnotations()..failSave = true;
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已有标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '草稿名称');
    await choose(tester, '#68A883');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      '草稿名称',
    );
    expect(find.text('绿色'), findsWidgets);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('删除标签'));
    await tester.pumpAndSettle();
    expect(find.text('将解除所有任务与日志的此标签标记，保留任务与日志内容。'), findsOneWidget);
    expect(repo.deletes, 0);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);
    expect(find.text('已有标签'), findsNothing);
  });
  testWidgets('删除首页条目后重载分页，不丢失后页标签', (tester) async {
    final repo = _ManagedAnnotations()
      ..definitions = [
        for (int i = 1; i <= 21; i++) TagLabel(i, '标签 $i', '#112233'),
      ];
    repo.readHook = (page, call) async {
      final int start = page * 20;
      final List<TagLabel> pageItems = repo.definitions
          .skip(start)
          .take(20)
          .toList();
      return AnnotationPage(pageItems, start + 20 >= repo.definitions.length);
    };
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();

    final Finder list = find.byType(ListView);
    await tester.drag(list, const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.text('更多标签'), findsOneWidget);

    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('删除标签').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);

    // 删除后服务端总数变为 20；原第 21 条前移到当前页，必须重新加载后仍可见。
    await tester.drag(list, const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.text('更多标签'), findsNothing);
    expect(find.text('标签 21'), findsOneWidget);
  });
  testWidgets('创建表单不读取全部颜色，十二色按四列三行直接展示', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    final reads = repo.reads.length;
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    expect(repo.reads.length, reads);
    final grid = tester.widget<GridView>(
      find.byKey(const Key('tag-fixed-palette')),
    );
    expect(
      (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount,
      4,
    );
    expect(grid.childrenDelegate.estimatedChildCount, 12);
    expect(find.byKey(const Key('tag-open-palette')), findsNothing);
    expect(find.byKey(const Key('tag-picker-hex')), findsNothing);
    expect(find.text('请选择一种颜色'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '创建'))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), '新标签');
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '创建'))
          .onPressed,
      isNull,
    );
    await choose(tester, '#D86A6A');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(repo.definitions.last.hex, '#D86A6A');
  });
  testWidgets('编辑非预设旧色：改名保留原色，主动选择后替换', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已有标签'));
    await tester.pumpAndSettle();
    expect(find.text('当前颜色（选择色块后替换）'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '只改名称');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repo.definitions.single.hex, '#112233');
    await tester.tap(find.text('只改名称'));
    await tester.pumpAndSettle();
    await choose(tester, '#648BC4');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repo.definitions.single.hex, '#648BC4');
  });
  testWidgets('允许多个标签选用同一预设色', (tester) async {
    final repo = _ManagedAnnotations()
      ..definitions = const [TagLabel(1, '已有标签', '#648BC4')];
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '同色标签');
    await choose(tester, '#648BC4');
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(repo.definitions.map((t) => t.hex), ['#648BC4', '#648BC4']);
  });
  testWidgets('取消创建不保存名称或选色，下次打开重新选择', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '未保存');
    await choose(tester, '#D86A6A');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repo.definitions.length, 1);
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('请选择一种颜色'), findsOneWidget);
  });
  testWidgets('根 Navigator 打开标签管理仍保留创始人依赖，不误报无权限', (tester) async {
    await tester.pumpWidget(launchHost('创始人'));
    await tester.tap(find.text('打开标签管理'));
    await tester.pumpAndSettle();
    expect(find.text('当前账号不能管理标签。'), findsNothing);
    expect(find.text('标签服务暂不可用。'), findsOneWidget);
  });
  testWidgets('根 Navigator 打开标签管理不扩大权限：管理员仍被拒绝', (tester) async {
    await tester.pumpWidget(launchHost('管理员'));
    await tester.tap(find.text('打开标签管理'));
    await tester.pumpAndSettle();
    expect(find.text('当前账号不能管理标签。'), findsOneWidget);
    expect(find.text('新建标签'), findsNothing);
  });
  testWidgets('A 创始人退出后 B 员工登录不复活旧标签管理页', (tester) async {
    final repo = FakeAuthRepository(
      session: fakeSession(
        user: fakeUser(
          id: 'A',
          username: 'alice',
          displayName: 'A 创始人',
          positionName: '创始人',
        ),
      ),
    );
    final handle = fakeRuntimeHandle(
      repository: repo,
      store: FailingSessionStore(),
    );
    addTearDown(handle.dispose);
    await handle.session.login(username: 'alice', password: 'secret');
    expect(handle.session.isSignedIn, isTrue);

    await tester.pumpWidget(rootApp(handle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开标签管理'));
    await tester.pumpAndSettle();
    expect(find.byType(TagManagementPage), findsOneWidget);
    expect(find.text('当前账号不能管理标签。'), findsNothing);

    expect(await handle.session.logout(), isTrue);
    // 退出后立刻登录 B：旧根 route 不能在新会话下取回 A 的捕获依赖。
    repo.session = fakeSession(
      user: fakeUser(
        id: 'B',
        username: 'bob',
        displayName: 'B 员工',
        positionName: '员工',
      ),
    );
    await handle.session.login(username: 'bob', password: 'secret');
    expect(handle.session.state.session?.user.username, 'bob');
    await tester.pump();
    expect(find.byType(TagManagementPage), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('打开标签管理'), findsOneWidget);
    expect(find.byType(TagManagementPage), findsNothing);
    expect(find.text('新建标签'), findsNothing);
    expect(find.text('当前账号不能管理标签。'), findsNothing);
  });

  testWidgets('保存中点击遮罩或系统返回不关闭，Completer完成后成功只生效一次并刷新父列表', (tester) async {
    final repo = _ManagedAnnotations();
    final gate = Completer<void>();
    repo.saveGate = gate;
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '待保存标签');
    await choose(tester, '#D86A6A');
    await tester.tap(find.text('创建'));
    await tester.pump();

    expect(repo.saveCalls, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('保存中…'), findsOneWidget);

    // 遮罩不可关闭。
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);

    // 系统返回也不可关闭。
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);

    // 保存中按钮禁用，重复点击不产生第二次请求。
    await tester.tap(find.text('保存中…'), warnIfMissed: false);
    await tester.pump();
    expect(repo.saveCalls, 1);

    repo.saveGate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('待保存标签'), findsOneWidget);
    expect(repo.saveCalls, 1);
  });

  testWidgets('保存中阻断重复提交，失败保留表单和错误可重试，空闲取消不提交', (tester) async {
    final repo = _ManagedAnnotations()
      ..failSave = true
      ..saveGate = Completer<void>();
    final gate = repo.saveGate!;
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '失败后重试');
    await choose(tester, '#68A883');
    await tester.tap(find.text('创建'));
    await tester.pump();

    expect(repo.saveCalls, 1);
    await tester.tap(find.text('保存中…'), warnIfMissed: false);
    await tester.pump();
    expect(repo.saveCalls, 1);

    repo.saveGate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      '失败后重试',
    );
    expect(find.text('绿色'), findsWidgets);
    expect(find.textContaining('网络不可达'), findsOneWidget);
    expect(repo.saveCalls, 1);

    // 失败后可以重试；成功后只关闭一次并刷新列表。
    repo.failSave = false;
    await tester.tap(find.text('创建'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('失败后重试'), findsOneWidget);
    expect(repo.saveCalls, 2);

    // 空闲取消只关闭弹窗，不调用保存。
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '取消不保存');
    await choose(tester, '#648BC4');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.saveCalls, 2);
    expect(repo.definitions.where((t) => t.content == '取消不保存'), isEmpty);
  });
}
