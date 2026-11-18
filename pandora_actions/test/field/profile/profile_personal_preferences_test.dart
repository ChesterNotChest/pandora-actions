import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';
import 'package:pandora_actions/field/features/profile/profile_controller.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_edit_section.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import 'profile_test_doubles.dart';

void main() {
  Future<void> overview(WidgetTester t, ProfileUser user) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 1100);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: FieldVisualStyle.cheerful.theme(Brightness.light),
        home: FieldProfilePage(
          repository: FakeProfileRepository(user: user),
          clock: fixedClock(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  const user = ProfileUser(
    id: '1',
    name: '员工',
    positionName: '团队长',
    email: 'hidden@example.com',
    phone: '13800138000',
    employmentDays: 99,
    employmentDuration: '2年3月4天',
  );
  for (final name in ['进入我的', '身份类字段只读', '未登记字段', '在职天数来自派生字段']) {
    testWidgets(name, (t) async {
      await overview(
        t,
        name == '未登记字段' ? const ProfileUser(id: '1', name: '员工') : user,
      );
      expect(find.text('在职天数'), findsOneWidget);
      expect(find.text('职位'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('hidden@example.com'), findsNothing);
      expect(find.text('13800138000'), findsNothing);
      if (name == '未登记字段') {
        expect(find.text('未记录'), findsWidgets);
      } else {
        expect(find.text('2年3月4天'), findsOneWidget);
        expect(find.text('在职 99 天'), findsNothing);
      }
      expect(t.takeException(), isNull);
    });
  }
  Future<(FieldProfileController, FakeProfileRepository)> editor(
    WidgetTester t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 1100);
    addTearDown(t.view.reset);
    final repo = FakeProfileRepository(user: user);
    final c = FieldProfileController(repository: repo, clock: fixedClock());
    addTearDown(c.dispose);
    c.setVisible(true);
    await c.load();
    await t.pumpWidget(
      MaterialApp(
        theme: FieldVisualStyle.cheerful.theme(Brightness.light),
        home: Scaffold(
          body: AnimatedBuilder(
            animation: c,
            builder: (_, _) =>
                ProfileEditSection(controller: c, onClose: () {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return (c, repo);
  }

  testWidgets('电话边界与控制字符', (t) async {
    final (c, repo) = await editor(t);
    final field = find.descendant(
      of: find.byKey(ProfileEditSection.phoneFieldKey),
      matching: find.byType(TextField),
    );
    await t.enterText(field, '138001380009999');
    expect(t.widget<TextField>(field).controller!.text, '13800138000');
    await t.enterText(field, 'a13800-138000b');
    expect(t.widget<TextField>(field).controller!.text, '13800138000');
    await t.enterText(field, '123');
    expect(await c.saveProfile(), isFalse);
    expect(repo.updateCalls, 0);
    expect(c.draft.email, 'hidden@example.com');
    expect(c.draftErrors[ProfileField.phone], isNotNull);
    await t.enterText(field, '13900139000');
    expect(await c.saveProfile(), isTrue);
    expect(repo.lastDraft!.phone, '13900139000');
    await t.enterText(field, '');
    expect(await c.saveProfile(), isTrue);
    expect(repo.lastDraft!.phone, '');
    expect(const ProfileDraft(phone: '12800138000').isValid, isFalse);
    expect(const ProfileDraft(phone: '13800138000').isValid, isTrue);
  });
  testWidgets('邮箱边界', (t) async {
    final (c, repo) = await editor(t);
    c.updateDraft(
      ProfileDraft(phone: '13800138000', email: '${'a' * 116}@example.com'),
    );
    expect(await c.saveProfile(), isTrue);
    c.updateDraft(
      ProfileDraft(phone: '13800138000', email: '${'a' * 117}@example.com'),
    );
    expect(await c.saveProfile(), isFalse);
    expect(repo.updateCalls, 1);
    c.updateDraft(const ProfileDraft(email: 'abc@def'));
    expect(await c.saveProfile(), isFalse);
  });
  testWidgets('生日边界', (t) async {
    final (c, _) = await editor(t);
    expect(ProfileField.values.map((e) => e.name), isNot(contains('birthday')));
    // 生日只读展示，不是可写字段，也没有独立日期控件或生日校验错误。
    expect(find.text('生日'), findsOneWidget);
    expect(find.byType(PaperOptionalDateField), findsNothing);
    expect(c.draftErrors, isEmpty);
  });
  testWidgets('MBTI 边界', (t) async {
    final (c, repo) = await editor(t);
    c.updateDraft(const ProfileDraft(mbti: 'ABCD'));
    expect(await c.saveProfile(), isFalse);
    expect(repo.updateCalls, 0);
    c.updateDraft(const ProfileDraft());
    expect(await c.saveProfile(), isTrue);
  });
  testWidgets('字段错误就近显示且保留草稿', (t) async {
    final (c, repo) = await editor(t);
    c.updateDraft(
      const ProfileDraft(
        email: 'draft@example.com',
        phone: '13800138000',
        mbti: 'INTJ',
      ),
    );
    repo.updateError = const ProfileFailure(
      ProfileFailureKind.validation,
      fieldErrors: {'phone': '服务端电话校验失败'},
    );
    await c.saveProfile();
    await t.pumpAndSettle();
    expect(c.draft.email, 'draft@example.com');
    expect(c.draft.mbti, 'INTJ');
    expect(c.draftErrors[ProfileField.phone], '服务端电话校验失败');
    expect(find.text('服务端电话校验失败'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
