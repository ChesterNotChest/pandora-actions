import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/auth_session_profile_port.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_branch_visibility.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

import 'support/field_auth_harness.dart';

/// 覆盖外壳提供给页面的公共契约本身：
/// 可见性作用域、依赖包、日志面控制器，以及入口共用主题。
void main() {
  group('FieldPageVisibilityScope', () {
    testWidgets('没有外壳时视为可见，并给出可用的惰性控制器', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(FieldPageVisibilityScope.maybeOf(captured), isNull);
      expect(FieldPageVisibilityScope.isPageVisible(captured), isTrue);
      final controller = FieldPageVisibilityScope.of(captured);
      expect(controller.isVisible, isTrue);
      expect(controller.generation.value, 0);
    });

    testWidgets('FieldPageScope 把可见性与控制器传给后代', (tester) async {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);
      late BuildContext captured;

      await tester.pumpWidget(
        MaterialApp(
          home: FieldPageScope(
            controller: controller,
            isVisible: false,
            child: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(FieldPageVisibilityScope.isPageVisible(captured), isFalse);
      expect(FieldPageVisibilityScope.of(captured), same(controller));
      expect(FieldPageVisibilityScope.maybeOf(captured), same(controller));
    });
  });

  group('FieldPageDependencies', () {
    testWidgets('没有 scope 时返回 none，不抛异常', (tester) async {
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final deps = FieldPageDependencies.of(captured);
      expect(deps.authRepository, isNull);
      expect(deps.sessionController, isNull);
      expect(deps.session, isNull);
      expect(deps.profileSession, isNull);
      expect(deps.isSignedIn, isFalse);
      expect(deps.user, isNull);
    });

    testWidgets('scope 存在时读到注入的真实会话', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      final dependencies = FieldPageDependencies.fromRuntime(
        sessionController: runtime.session,
      );
      late BuildContext captured;
      await tester.pumpWidget(
        MaterialApp(
          home: FieldPageDependenciesScope(
            dependencies: dependencies,
            child: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      final deps = FieldPageDependencies.of(captured);
      expect(deps, same(dependencies));
      expect(deps.isSignedIn, isTrue);
      expect(deps.user?.displayName, '张三');
      expect(deps.authRepository, same(runtime.authRepository));
      expect(deps.profileSession, isA<AuthSessionProfilePort>());
    });
  });

  group('FieldBranchVisibilityScope（每栏一份可见性）', () {
    testWidgets('没有 scope 时页面按可见处理，不假装不可见', (tester) async {
      final controller = FieldPageVisibilityController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: FieldBranchPageScope(
            branch: FieldBranch.home,
            child: Builder(
              builder: (BuildContext context) => Text(
                'visible:${FieldPageVisibilityScope.isPageVisible(context)}',
              ),
            ),
          ),
        ),
      );

      expect(find.text('visible:true'), findsOneWidget);
    });

    testWidgets('每个栏拿到自己的控制器，只有激活栏可见', (tester) async {
      final Map<FieldBranch, FieldPageVisibilityController> controllers =
          <FieldBranch, FieldPageVisibilityController>{
            for (final FieldBranch branch in FieldBranch.values)
              branch: FieldPageVisibilityController(
                visible: branch == FieldBranch.home,
              ),
          };
      addTearDown(() {
        for (final controller in controllers.values) {
          controller.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: FieldBranchVisibilityScope(
            controllers: controllers,
            activeBranch: FieldBranch.home,
            child: Column(
              children: <Widget>[
                for (final FieldBranch branch in FieldBranch.values)
                  FieldBranchPageScope(
                    branch: branch,
                    child: Builder(
                      builder: (BuildContext context) => Text(
                        '${branch.name}:'
                        '${FieldPageVisibilityScope.isPageVisible(context)}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('home:true'), findsOneWidget);
      for (final FieldBranch branch in <FieldBranch>[
        FieldBranch.calendar,
        FieldBranch.journal,
        FieldBranch.ai,
        FieldBranch.profile,
      ]) {
        expect(find.text('${branch.name}:false'), findsOneWidget);
      }
    });
  });

  group('JournalFaceController', () {
    test('初始为日志面，翻转后到另一面并可翻回', () {
      final controller = JournalFaceController();
      addTearDown(controller.dispose);

      expect(controller.value, JournalFace.journal);
      expect(controller.other, JournalFace.personalTopTasks);

      controller.toggle();
      expect(controller.value, JournalFace.personalTopTasks);
      expect(controller.other, JournalFace.journal);

      controller.toggle();
      expect(controller.value, JournalFace.journal);
    });

    test('文案随目标面变化，两面互不相同且简短', () {
      final controller = JournalFaceController();
      addTearDown(controller.dispose);

      final onJournal = controller.flipTooltip;
      controller.show(JournalFace.personalTopTasks);
      final onTopTasks = controller.flipTooltip;

      expect(onJournal, '切换到个人十大任务');
      expect(onTopTasks, '切换到日志');
      expect(onJournal, isNot(onTopTasks));
      expect(onJournal.length, lessThanOrEqualTo(12));
      expect(onTopTasks.length, lessThanOrEqualTo(12));
    });

    test('切到同一面不重复通知', () {
      final controller = JournalFaceController();
      addTearDown(controller.dispose);
      var notified = 0;
      controller.addListener(() => notified++);

      controller.show(JournalFace.journal);
      expect(notified, 0);

      controller.show(JournalFace.personalTopTasks);
      expect(notified, 1);
    });
  });

  group('入口共用主题', () {
    testWidgets('FieldApp 使用共用浅深主题与内嵌中文字体', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await pumpFrames(tester);

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme?.colorScheme.brightness, Brightness.light);
      expect(app.darkTheme?.colorScheme.brightness, Brightness.dark);
      expect(app.title, 'Pandora Actions');

      final context = tester.element(find.byType(Scaffold).first);
      expect(
        Theme.of(context).textTheme.bodyMedium?.fontFamily,
        AppTheme.fontFamily,
      );
    });

    testWidgets('未登录时只呈现登录页，不出现假登录成功提示', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await pumpFrames(tester);

      // 失败关闭：没有会话上下文时停在登录页，且不伪装成已登录。
      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(find.textContaining('登录成功'), findsNothing);
      expect(find.byType(Scaffold), findsWidgets);
    });
  });
}
