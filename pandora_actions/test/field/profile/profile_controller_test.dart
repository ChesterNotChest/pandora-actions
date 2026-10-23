import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/profile/profile_controller.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';

import 'profile_test_doubles.dart';

void main() {
  const ProfileMonth february = ProfileMonth(2026, 2);

  FieldProfileController controllerWith({
    FakeProfileRepository? repository,
    FakeProfileSession? session,
    ProfileClock? clock,
  }) {
    final FieldProfileController controller = FieldProfileController(
      repository: repository,
      session: session,
      clock: clock ?? fixedClock(),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  group('读取：可见性、合并、过期响应与失败区分', () {
    test('不可见时不发请求；可见后按东八区当前月读取一次', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          savedDays: <int>[3, 3, 5],
          referencedTaskIds: <String>['t-1', 't-2', 't-1'],
        ),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      await controller.load();
      await settleAsync();
      expect(repo.readProfileCalls, 0);
      expect(repo.readStatsCalls, 0);
      expect(controller.profilePhase, ProfileRegionPhase.idle);

      controller.setVisible(true);
      await settleAsync();

      expect(repo.readProfileCalls, 1);
      expect(repo.readStatsCalls, 1);
      expect(repo.lastStatsMonth, february);
      expect(controller.month, february);
      expect(controller.profilePhase, ProfileRegionPhase.ready);
      expect(controller.activityPhase, ProfileRegionPhase.ready);
      expect(controller.user?.name, '张三');
      expect(controller.activity?.activeDayCount, 2);
      expect(controller.activity?.workloadTaskCount, 2);
    });

    test('未注入端口时显式失败：不呈现推测资料，也不把失败当零值', () async {
      final FieldProfileController controller = controllerWith();

      controller.setVisible(true);
      await settleAsync();

      expect(controller.profilePhase, ProfileRegionPhase.failed);
      expect(controller.profileError, isA<BackendUnavailable>());
      expect(controller.user, isNull);
      expect(controller.activityPhase, ProfileRegionPhase.failed);
      expect(controller.activityError, isA<BackendUnavailable>());
      expect(controller.activity, isNull);
    });

    test('资料与统计各自独立成败，互不替代，也不保留旧数值', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: february,
          referencedTaskIds: <String>['t-1', 't-2', 't-1'],
        ),
        profileError: const BackendUnavailable('读取本人资料'),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      expect(controller.profilePhase, ProfileRegionPhase.failed);
      expect(controller.user, isNull);
      expect(controller.activityPhase, ProfileRegionPhase.ready);
      expect(controller.activity?.workloadTaskCount, 2);

      repo.profileError = null;
      repo.statsError = const ProfileFailure(ProfileFailureKind.network);
      await controller.load(refresh: true);

      expect(controller.profilePhase, ProfileRegionPhase.ready);
      expect(controller.activityPhase, ProfileRegionPhase.failed);
      expect(controller.activity, isNull);
    });

    test('权限不足与登录失效分别呈现', () async {
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(
          profileError: const ProfileFailure(ProfileFailureKind.forbidden),
          statsError: const ProfileFailure(ProfileFailureKind.unauthenticated),
        ),
      );

      controller.setVisible(true);
      await settleAsync();

      expect(controller.profilePhase, ProfileRegionPhase.denied);
      expect(controller.activityPhase, ProfileRegionPhase.unauthenticated);
    });

    test('同一区域在途请求合并为一次', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      repo.statsGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      expect(repo.readProfileCalls, 1);
      expect(repo.readStatsCalls, 1);

      await controller.load();
      expect(repo.readProfileCalls, 1);
      expect(repo.readStatsCalls, 1);

      repo.profileGate!.complete();
      repo.statsGate!.complete();
      await settleAsync();
      expect(controller.profilePhase, ProfileRegionPhase.ready);
      expect(controller.activityPhase, ProfileRegionPhase.ready);
    });

    test('刷新作废旧轮次：迟到的旧响应不回写', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      repo.gateFirstProfileCallOnly = true;
      repo.setUser(userZhang(name: '张三'));
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      expect(repo.readProfileCalls, 1);
      expect(controller.profilePhase, ProfileRegionPhase.loading);

      repo.setUser(userZhang(name: '李四'));
      await controller.load(refresh: true);
      expect(controller.user?.name, '李四');

      repo.profileGate!.complete(); // 第一轮的迟到响应（张三）
      await settleAsync();
      expect(controller.user?.name, '李四');
      expect(controller.profilePhase, ProfileRegionPhase.ready);
    });

    test('跨月自动切换窗口，并重新读取新月份的统计', () async {
      DateTime now = DateTime.utc(2026, 1, 15);
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
        clock: ProfileClock(nowProvider: () => now),
      );

      controller.setVisible(true);
      await settleAsync();
      expect(controller.month, const ProfileMonth(2026, 1));
      expect(repo.lastStatsMonth, const ProfileMonth(2026, 1));
      expect(controller.activity?.month, const ProfileMonth(2026, 1));

      now = DateTime.utc(2026, 2, 3);
      await controller.load();

      expect(controller.month, const ProfileMonth(2026, 2));
      expect(repo.lastStatsMonth, const ProfileMonth(2026, 2));
      expect(controller.activity?.month, const ProfileMonth(2026, 2));
    });

    test('返回其它月份的统计被视为过期结果并丢弃', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        stats: ProfileMonthlyStats.of(
          month: const ProfileMonth(2026, 1),
          savedDays: <int>[3],
        ),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();

      expect(controller.month, february);
      expect(controller.activityPhase, ProfileRegionPhase.failed);
      expect(controller.activity, isNull);
      expect(controller.activityError, isA<ProfileFailure>());
    });

    test('离开可见范围作废在途读取、收回加载态，回来重新读取', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      repo.statsGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      expect(controller.profilePhase, ProfileRegionPhase.loading);
      expect(controller.activityPhase, ProfileRegionPhase.loading);

      controller.setVisible(false);
      expect(controller.profilePhase, ProfileRegionPhase.idle);
      expect(controller.activityPhase, ProfileRegionPhase.idle);

      repo.profileGate!.complete();
      repo.statsGate!.complete();
      await settleAsync();
      expect(controller.user, isNull);
      expect(controller.profilePhase, ProfileRegionPhase.idle);

      repo.profileGate = null;
      repo.statsGate = null;
      controller.setVisible(true);
      await settleAsync();
      expect(repo.readProfileCalls, 2);
      expect(controller.profilePhase, ProfileRegionPhase.ready);
    });

    test('dispose 后迟到的响应不写状态、不抛异常', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      final FieldProfileController controller = FieldProfileController(
        repository: repo,
        clock: fixedClock(),
      );

      controller.setVisible(true);
      await settleAsync();
      controller.dispose();
      repo.profileGate!.complete();
      await settleAsync();
    });
  });

  group('草稿：保留未保存编辑', () {
    test('beginEdit 以服务端资料为基线，刷新不覆盖未保存草稿', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();

      expect(controller.hasDraft, isTrue);
      expect(controller.draft.email, 'zhangsan@example.com');
      expect(controller.draft.birthday, DateTime(1990, 1, 1));
      expect(controller.draftDirty, isFalse);

      controller.updateDraft(
        controller.draft.copyWith(email: 'zhangsanfeng@example.com'),
      );
      expect(controller.draftDirty, isTrue);

      repo.setUser(userZhang(email: 'server@example.com'));
      await controller.load(refresh: true);

      expect(controller.user?.email, 'server@example.com');
      expect(controller.draft.email, 'zhangsanfeng@example.com');
      expect(controller.hasDraft, isTrue);
      expect(controller.draftDirty, isTrue);
    });

    test('discardDraft 回到服务端资料', () async {
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(email: 'temp@example.com'));

      controller.discardDraft();

      expect(controller.hasDraft, isFalse);
      expect(controller.draft.email, 'zhangsan@example.com');
      expect(controller.draftDirty, isFalse);
    });

    test('资料未读到时进入编辑：不把空表单当草稿，读取后按服务端值初始化', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();

      expect(controller.hasDraft, isFalse);
      expect(controller.draft.isEmpty, isTrue);

      repo.profileGate!.complete();
      await settleAsync();

      expect(controller.user?.email, 'zhangsan@example.com');
      expect(controller.draft.email, 'zhangsan@example.com');
      expect(controller.draftDirty, isFalse);
    });

    test('资料未读到时用户已输入：迟到的资料不覆盖草稿', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(email: 'user@example.com'));

      repo.profileGate!.complete();
      await settleAsync();

      expect(controller.user?.name, '张三');
      expect(controller.draft.email, 'user@example.com');
      expect(controller.hasDraft, isTrue);
    });
  });

  group('保存本人资料', () {
    test('成功以服务端确认值为准，并清掉草稿', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        ProfileDraft(
          email: ' zhangsanfeng@example.com ',
          birthday: DateTime(1995, 5, 6),
          phone: '010-12345678',
          mbti: 'enfp',
        ),
      );

      final bool ok = await controller.saveProfile();

      expect(ok, isTrue);
      expect(repo.updateCalls, 1);
      expect(repo.lastDraft?.email, ' zhangsanfeng@example.com ');
      expect(repo.lastDraft?.birthday, DateTime(1995, 5, 6));
      expect(controller.user?.email, 'zhangsanfeng@example.com');
      expect(controller.user?.birthday, DateTime(1995, 5, 6));
      expect(controller.user?.mbti, 'ENFP');
      expect(controller.hasDraft, isFalse);
      expect(controller.draft.email, 'zhangsanfeng@example.com');
      expect(controller.savePhase, ProfileSubmitPhase.succeeded);
      expect(controller.draftErrors, isEmpty);
    });

    test('留空电话/邮箱/MBTI 清除，生日 null 保留并回读服务端原值', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        user: userZhang(
          birthday: DateTime(1990, 1, 1),
          phone: '+86 138-0000-0000',
          mbti: 'INTJ',
        ),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        const ProfileDraft(email: '', phone: '', mbti: ''),
      );
      expect(controller.draftDirty, isTrue);

      final bool ok = await controller.saveProfile();

      expect(ok, isTrue);
      // 请求形状：电话/邮箱/MBTI 空文本（清除），生日 null（保留）。
      expect(repo.lastDraft?.email, '');
      expect(repo.lastDraft?.birthday, isNull);
      expect(repo.lastDraft?.phone, '');
      expect(repo.lastDraft?.mbti, '');
      // 回读一致性：服务端保留生日，页面不把它说成已清空，也不显示哨兵日期。
      expect(controller.user?.birthday, DateTime(1990, 1, 1));
      expect(controller.user?.email, isNull);
      expect(controller.user?.phone, isNull);
      expect(controller.user?.mbti, isNull);
      expect(controller.draft.birthday, DateTime(1990, 1, 1));
      expect(controller.draft.email, '');
      expect(controller.draft.phone, '');
      expect(controller.draft.mbti, '');
      expect(controller.draftDirty, isFalse);
      expect(controller.savePhase, ProfileSubmitPhase.succeeded);
    });

    test('校验失败不发请求，草稿保留并给出字段文字', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(email: 'abc@def'));

      final bool ok = await controller.saveProfile();

      expect(ok, isFalse);
      expect(repo.updateCalls, 0);
      expect(
        controller.draftErrors[ProfileField.email],
        '邮箱请填写如 name@example.com 的地址',
      );
      expect(controller.savePhase, ProfileSubmitPhase.failed);
      expect(controller.hasDraft, isTrue);
      expect(controller.user?.name, '张三');
    });

    test('服务端失败保留输入、回填字段错误、不伪装成功', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        updateError: const ProfileFailure(
          ProfileFailureKind.validation,
          fieldErrors: <String, String>{'phone': '号码格式不正确'},
        ),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        const ProfileDraft(email: 'zhangsanfeng@example.com', phone: '138abc'),
      );

      final bool ok = await controller.saveProfile();

      expect(ok, isFalse);
      expect(controller.savePhase, ProfileSubmitPhase.failed);
      expect(controller.saveError, isA<ProfileFailure>());
      expect(controller.draftErrors[ProfileField.phone], '号码格式不正确');
      expect(controller.draft.email, 'zhangsanfeng@example.com');
      expect(controller.hasDraft, isTrue);
      expect(controller.user?.name, '张三');
    });

    test('相同草稿再次同步（光标/选择变化）不清掉失败提示', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        updateError: const ProfileFailure(ProfileFailureKind.network),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      final ProfileDraft draft = controller.draft;
      expect(await controller.saveProfile(), isFalse);
      expect(controller.savePhase, ProfileSubmitPhase.failed);

      // 输入框在焦点/选择变化时会用**同一个**草稿再同步一次。
      controller.updateDraft(draft);

      expect(controller.savePhase, ProfileSubmitPhase.failed);
      expect(controller.saveError, isA<ProfileFailure>());
      // 真正改动内容时才清掉旧的提交结果。
      controller.updateDraft(draft.copyWith(email: 'new@example.com'));
      expect(controller.savePhase, ProfileSubmitPhase.idle);
      expect(controller.saveError, isNull);
    });

    test('提交中重复调用被忽略', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.updateGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        const ProfileDraft(email: 'zhangsanfeng@example.com'),
      );

      final Future<bool> first = controller.saveProfile();
      final bool second = await controller.saveProfile();

      expect(second, isFalse);
      expect(controller.isSaving, isTrue);
      expect(repo.updateCalls, 1);

      repo.updateGate!.complete();
      expect(await first, isTrue);
      expect(repo.updateCalls, 1);
    });

    test('没有基线（资料未读到）时不发请求', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        profileError: const BackendUnavailable('读取本人资料'),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      expect(controller.user, isNull);

      expect(await controller.saveProfile(), isFalse);
      expect(repo.updateCalls, 0);
    });
  });

  group('修改本人密码', () {
    test('校验失败不发请求', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      final bool ok = await controller.changeOwnPassword(
        const ProfilePasswordDraft(newPassword: 'new-pass-1'),
      );

      expect(ok, isFalse);
      expect(repo.passwordCalls, 0);
      expect(
        controller.passwordErrors[ProfilePasswordField.currentPassword],
        '请输入当前密码',
      );
      expect(controller.passwordPhase, ProfileSubmitPhase.failed);
    });

    test('成功：请求带当前密码核验，控制器不保留密码内容', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession session = FakeProfileSession();
      final FieldProfileController controller = controllerWith(
        repository: repo,
        session: session,
      );

      final bool ok = await controller.changeOwnPassword(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'new-pass-1',
          confirmPassword: 'new-pass-1',
        ),
      );

      expect(ok, isTrue);
      expect(repo.passwordCalls, 1);
      expect(repo.lastPasswordChange?.currentPassword, 'old-pass-1');
      expect(repo.lastPasswordChange?.newPassword, 'new-pass-1');
      expect(controller.passwordPhase, ProfileSubmitPhase.succeeded);
      expect(controller.passwordError, isNull);
      expect(controller.passwordErrors, isEmpty);
      // 改密成功只清本机会话，不再发 logout 假请求。
      expect(session.clearAfterPasswordCalls, 1);
      expect(session.revokeCalls, 0);
      expect(session.clearCalls, 0);
      expect(controller.passwordReauthRequired, isFalse);
    });

    test('成功但本机会话清理失败：改密仍算成功并明确要求重新登录', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FakeProfileSession session = FakeProfileSession(
        clearAfterPasswordError: StateError('storage unavailable'),
      );
      final FieldProfileController controller = controllerWith(
        repository: repo,
        session: session,
      );

      final bool ok = await controller.changeOwnPassword(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'new-pass-1',
          confirmPassword: 'new-pass-1',
        ),
      );

      expect(ok, isTrue);
      expect(repo.passwordCalls, 1);
      expect(controller.passwordPhase, ProfileSubmitPhase.succeeded);
      expect(controller.passwordReauthRequired, isTrue);
      expect(controller.passwordSessionClearError, isNotNull);
      expect(session.clearAfterPasswordCalls, 1);
      expect(session.revokeCalls, 0);
    });

    test('当前密码核验失败：如实失败，不宣称已修改并保持会话', () async {
      final FakeProfileRepository repo = FakeProfileRepository(
        passwordError: const ProfileFailure(
          ProfileFailureKind.unauthenticated,
          message: '当前密码不正确',
        ),
      );
      final FakeProfileSession session = FakeProfileSession();
      final FieldProfileController controller = controllerWith(
        repository: repo,
        session: session,
      );

      final bool ok = await controller.changeOwnPassword(
        const ProfilePasswordDraft(
          currentPassword: 'wrong-pass',
          newPassword: 'new-pass-1',
          confirmPassword: 'new-pass-1',
        ),
      );

      expect(ok, isFalse);
      expect(controller.passwordPhase, ProfileSubmitPhase.failed);
      expect(controller.passwordError, isA<ProfileFailure>());
      expect(controller.passwordReauthRequired, isFalse);
      expect(session.clearAfterPasswordCalls, 0);
      expect(session.revokeCalls, 0);
    });

    test('提交中重复调用与结果重置', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.passwordGate = Completer<void>();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      final Future<bool> first = controller.changeOwnPassword(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'new-pass-1',
          confirmPassword: 'new-pass-1',
        ),
      );
      expect(
        await controller.changeOwnPassword(
          const ProfilePasswordDraft(
            currentPassword: 'old-pass-1',
            newPassword: 'new-pass-1',
            confirmPassword: 'new-pass-1',
          ),
        ),
        isFalse,
      );
      expect(repo.passwordCalls, 1);

      repo.passwordGate!.complete();
      expect(await first, isTrue);

      controller.resetPasswordResult();
      expect(controller.passwordPhase, ProfileSubmitPhase.idle);
      expect(controller.passwordErrors, isEmpty);
      expect(controller.passwordError, isNull);
    });
  });

  group('退出登录', () {
    test('未确认时不产生任何会话调用，也不进入退出完成', () async {
      final FakeProfileSession session = FakeProfileSession();
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
        session: session,
      );

      controller.setVisible(true);
      await settleAsync();

      expect(session.calls, isEmpty);
      expect(controller.logoutPhase, ProfileLogoutPhase.idle);
      expect(controller.isSignedOut, isFalse);
      expect(controller.user, isNotNull);
    });

    test('撤销失败：如实失败、保留当前状态、可重试', () async {
      final FakeProfileSession session = FakeProfileSession(
        revokeError: const BackendUnavailable('撤销会话凭据'),
      );
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
        session: session,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(email: 'draft@example.com'));

      final bool first = await controller.confirmLogout();

      expect(first, isFalse);
      expect(controller.logoutPhase, ProfileLogoutPhase.failed);
      expect(controller.isSignedOut, isFalse);
      expect(controller.sessionRevoked, isFalse);
      expect(controller.logoutError, isA<BackendUnavailable>());
      expect(controller.user?.name, '张三');
      expect(controller.hasDraft, isTrue);
      expect(session.clearCalls, 0);

      session.revokeError = null;
      final bool second = await controller.confirmLogout();

      expect(second, isTrue);
      expect(controller.isSignedOut, isTrue);
      expect(session.calls, <String>['revoke', 'revoke', 'clear']);
      expect(controller.user, isNull);
    });

    test('服务端已失效但本机清理失败：不进入退出完成，重试不重复撤销', () async {
      final FakeProfileSession session = FakeProfileSession(
        clearError: const BackendUnavailable('清理本机会话与缓存'),
      );
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
        session: session,
      );

      controller.setVisible(true);
      await settleAsync();

      final bool first = await controller.confirmLogout();

      expect(first, isFalse);
      expect(controller.sessionRevoked, isTrue);
      expect(controller.logoutPhase, ProfileLogoutPhase.failed);
      expect(controller.isSignedOut, isFalse);
      expect(controller.user, isNotNull);

      session.clearError = null;
      final bool second = await controller.confirmLogout();

      expect(second, isTrue);
      expect(session.revokeCalls, 1);
      expect(session.calls, <String>['revoke', 'clear', 'clear']);
    });

    test('成功：先服务端撤销、后本机清理，并清空上一用户的资料/统计/草稿', () async {
      final FakeProfileSession session = FakeProfileSession();
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
        session: session,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(email: 'draft@example.com'));

      final bool done = await controller.confirmLogout();

      expect(done, isTrue);
      expect(session.calls, <String>['revoke', 'clear']);
      expect(controller.isSignedOut, isTrue);
      expect(controller.sessionRevoked, isTrue);
      expect(controller.user, isNull);
      expect(controller.activity, isNull);
      expect(controller.hasDraft, isFalse);
      expect(controller.draft.isEmpty, isTrue);
      expect(controller.profilePhase, ProfileRegionPhase.idle);
      expect(controller.activityPhase, ProfileRegionPhase.idle);
    });

    test('退出后迟到响应不回写上一用户数据；已退出后不再读取', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      repo.profileGate = Completer<void>();
      repo.gateFirstProfileCallOnly = true;
      final FieldProfileController controller = controllerWith(
        repository: repo,
        session: FakeProfileSession(),
      );

      controller.setVisible(true);
      await settleAsync();
      expect(controller.profilePhase, ProfileRegionPhase.loading);

      expect(await controller.confirmLogout(), isTrue);

      repo.profileGate!.complete();
      await settleAsync();

      expect(controller.user, isNull);
      expect(controller.profilePhase, ProfileRegionPhase.idle);

      final int callsBefore = repo.readProfileCalls;
      controller.setVisible(false);
      controller.setVisible(true);
      await settleAsync();
      expect(repo.readProfileCalls, callsBefore);
    });

    test('重复确认退出不重复撤销', () async {
      final FakeProfileSession session = FakeProfileSession();
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
        session: session,
      );

      controller.setVisible(true);
      await settleAsync();

      expect(await controller.confirmLogout(), isTrue);
      expect(await controller.confirmLogout(), isTrue);
      expect(session.revokeCalls, 1);
      expect(session.clearCalls, 1);
    });
  });

  group('Q-97：字段边界', () {
    test('姓名/电话/年龄超界不发请求，并给出字段文字', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        ProfileDraft(
          email: 'abc@def',
          birthday: DateTime.now().add(const Duration(days: 2)),
          phone: '1' * 33,
          mbti: 'intj',
        ),
      );

      expect(await controller.saveProfile(), isFalse);
      expect(repo.updateCalls, 0);
      expect(controller.draftErrors[ProfileField.email], contains('@'));
      expect(controller.draftErrors[ProfileField.birthday], contains('晚于今天'));
      expect(controller.draftErrors[ProfileField.phone], contains('32'));
      expect(controller.hasDraft, isTrue);
    });

    test('边界值本身允许保存：邮箱 128、生日今天、电话 32、MBTI 合法', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      // 「今天」取控制器时钟的业务今天（`fixedClock()` = 2026-02-15），
      // 而不是设备本地日：生日上界按业务时区判定，两者在跨日窗口并不相等。
      final DateTime today = DateTime(2026, 2, 15);
      final String email128 = '${'a' * 116}@example.com';

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(
        ProfileDraft(
          email: email128,
          birthday: today,
          phone: '1' * 32,
          mbti: 'intj',
        ),
      );

      expect(await controller.saveProfile(), isTrue);
      expect(repo.updateCalls, 1);
      expect(repo.lastDraft?.email.length, 128);
      expect(repo.lastDraft?.birthday, today);
      expect(repo.lastDraft?.phone.runes.length, 32);
    });

    test('MBTI 非 16 型（IIII）不发请求并给出文字', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      controller.setVisible(true);
      await settleAsync();
      controller.beginEdit();
      controller.updateDraft(const ProfileDraft(mbti: 'IIII'));

      expect(await controller.saveProfile(), isFalse);
      expect(repo.updateCalls, 0);
      expect(controller.draftErrors[ProfileField.mbti], contains('16 型'));
      expect(controller.hasDraft, isTrue);
    });

    test('新密码不足 8 个字符不发请求；8 个字符可提交', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      expect(
        await controller.changeOwnPassword(
          const ProfilePasswordDraft(
            currentPassword: 'old-pass-1',
            newPassword: '1234567',
            confirmPassword: '1234567',
          ),
        ),
        isFalse,
      );
      expect(repo.passwordCalls, 0);
      expect(
        controller.passwordErrors[ProfilePasswordField.newPassword],
        '新密码至少 8 个字符',
      );

      expect(
        await controller.changeOwnPassword(
          const ProfilePasswordDraft(
            currentPassword: 'old-pass-1',
            newPassword: '12345678',
            confirmPassword: '12345678',
          ),
        ),
        isTrue,
      );
      expect(repo.passwordCalls, 1);
      expect(repo.lastPasswordChange?.newPassword, '12345678');
    });

    test('新密码超过 72 UTF-8 字节不发请求', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      final bool ok = await controller.changeOwnPassword(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'a' * 73,
          confirmPassword: 'a' * 73,
        ),
      );

      expect(ok, isFalse);
      expect(repo.passwordCalls, 0);
      expect(
        controller.passwordErrors[ProfilePasswordField.newPassword],
        '新密码不能超过 72 字节',
      );
    });

    test('必填与两次一致仍然校验（必要结构检查）', () async {
      final FakeProfileRepository repo = FakeProfileRepository();
      final FieldProfileController controller = controllerWith(
        repository: repo,
      );

      expect(
        await controller.changeOwnPassword(
          const ProfilePasswordDraft(
            currentPassword: 'old-pass-1',
            newPassword: 'new-pass-1',
            confirmPassword: 'new-pass-2',
          ),
        ),
        isFalse,
      );
      expect(repo.passwordCalls, 0);
      expect(
        controller.passwordErrors[ProfilePasswordField.confirmPassword],
        '两次输入的新密码不一致',
      );
    });
  });

  group('会话端口接线：显式注入 > 运行时解析 > 显式失败', () {
    test('未注入时用运行时解析结果完成撤销与本端清理', () async {
      final FakeProfileSession runtime = FakeProfileSession();
      final FieldProfileController controller = FieldProfileController(
        repository: FakeProfileRepository(),
        sessionResolver: () => runtime,
        clock: fixedClock(),
      );
      addTearDown(controller.dispose);

      controller.setVisible(true);
      await settleAsync();
      expect(controller.sessionPort, same(runtime));

      expect(await controller.confirmLogout(), isTrue);
      expect(runtime.calls, <String>['revoke', 'clear']);
    });

    test('显式注入的端口优先于运行时解析', () async {
      final FakeProfileSession injected = FakeProfileSession();
      final FakeProfileSession runtime = FakeProfileSession();
      final FieldProfileController controller = FieldProfileController(
        repository: FakeProfileRepository(),
        session: injected,
        sessionResolver: () => runtime,
        clock: fixedClock(),
      );
      addTearDown(controller.dispose);

      controller.setVisible(true);
      await settleAsync();

      expect(await controller.confirmLogout(), isTrue);
      expect(injected.calls, <String>['revoke', 'clear']);
      expect(runtime.calls, isEmpty);
    });

    test('既未注入也无运行时解析：显式失败，保留会话与资料', () async {
      final FieldProfileController controller = controllerWith(
        repository: FakeProfileRepository(),
      );

      controller.setVisible(true);
      await settleAsync();

      expect(controller.sessionPort, isA<UnavailableProfileSession>());
      expect(await controller.confirmLogout(), isFalse);
      expect(controller.isSignedOut, isFalse);
      expect(controller.sessionRevoked, isFalse);
      expect(controller.user, isNotNull);
    });
  });
}
