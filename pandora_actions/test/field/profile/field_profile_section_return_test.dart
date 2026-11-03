import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/features/profile/profile_password_section.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import '../navigation/support/field_auth_harness.dart';
import 'profile_test_doubles.dart';

void main() {
  Future<GoRouter> pumpFieldApp(
    WidgetTester tester,
    FakeProfileRepository repository,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);

    await tester.pumpWidget(
      FieldAuthHarness.app(
        runtime,
        slots: FieldPageSlots(
          profile: (_) =>
              FieldProfilePage(repository: repository, clock: fixedClock()),
          profileSection: (_, section) => FieldProfilePage(
            repository: repository,
            clock: fixedClock(),
            section: section,
          ),
        ),
      ),
    );
    await pumpFrames(tester, frames: 8);
    return GoRouter.of(tester.element(find.byType(FieldShell)));
  }

  void expectOverview() {
    expect(find.byType(ProfileEditSection), findsNothing);
    expect(find.byType(ProfilePasswordSection), findsNothing);
    expect(find.byKey(ProfileOverviewSection.editEntryKey), findsOneWidget);
    expect(find.byKey(ProfileOverviewSection.passwordEntryKey), findsOneWidget);
  }

  group('修改个人信息子分区返回', () {
    testWidgets('页眉返回一次从编辑路由回到概览并同步路径', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profileEdit);
      await pumpFrames(tester);
      expect(find.byType(ProfileEditSection), findsOneWidget);

      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('系统返回一次从编辑路由回到概览并同步路径', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profileEdit);
      await pumpFrames(tester);
      expect(find.byType(ProfileEditSection), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('从概览进入编辑后页眉返回一次即回概览', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profile);
      await pumpFrames(tester);
      await tester.tap(find.byKey(ProfileOverviewSection.editEntryKey));
      await pumpFrames(tester);
      expect(find.byType(ProfileEditSection), findsOneWidget);

      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('从概览进入编辑后系统返回一次即回概览', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profile);
      await pumpFrames(tester);
      await tester.tap(find.byKey(ProfileOverviewSection.editEntryKey));
      await pumpFrames(tester);
      expect(find.byType(ProfileEditSection), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });
  });

  group('修改密码子分区返回', () {
    testWidgets('页眉返回一次从密码路由回到概览并同步路径', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profilePassword);
      await pumpFrames(tester);
      expect(find.byType(ProfilePasswordSection), findsOneWidget);

      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('系统返回一次从密码路由回到概览并同步路径', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profilePassword);
      await pumpFrames(tester);
      expect(find.byType(ProfilePasswordSection), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('从概览进入改密后页眉返回一次即回概览', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profile);
      await pumpFrames(tester);
      await tester.tap(find.byKey(ProfileOverviewSection.passwordEntryKey));
      await pumpFrames(tester);
      expect(find.byType(ProfilePasswordSection), findsOneWidget);

      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });

    testWidgets('从概览进入改密后系统返回一次即回概览', (tester) async {
      final router = await pumpFieldApp(tester, FakeProfileRepository());
      router.go(FieldRoutes.profile);
      await pumpFrames(tester);
      await tester.tap(find.byKey(ProfileOverviewSection.passwordEntryKey));
      await pumpFrames(tester);
      expect(find.byType(ProfilePasswordSection), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester, frames: 8);

      expect(router.state.uri.path, FieldRoutes.profile);
      expectOverview();
    });
  });
}
