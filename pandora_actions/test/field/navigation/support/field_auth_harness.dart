import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';

import '../../../core/auth/fakes.dart';

export 'pump_support.dart';

/// 员工端导航测试的会话装配。
///
/// 生产路径上 `FieldApp` **必须**从 `RuntimeScope` 取会话；未登录一律停在登录页。
/// 这里提供两种明确的替身：未登录与已登录。它们只是测试替身，
/// 不出现在生产代码里，也不构成生产回退。
class FieldAuthHarness {
  const FieldAuthHarness._();

  /// 未登录运行时：**与生产启动一致**地恢复一次本机会话。
  ///
  /// 生产入口 `ClientBootstrap.start(restoreSessionOnStart: true)` 会把状态从
  /// `unknown` 推进到 `signedOut`/`signedIn`。测试若跳过这一步，会话门会停在
  /// `AuthGate.wait` 的「正在恢复」占位上（那是**合法且无期限**的等待态），
  /// `pumpAndSettle` 就会一直等下去——那是测试接线漏了启动步骤，不是产品缺陷。
  static Future<RuntimeHandle> signedOutRuntime({
    AuthRepository? repository,
    SessionStore? store,
  }) async {
    final RuntimeHandle handle = fakeRuntimeHandle(
      endpoint: ClientEndpoint.field,
      repository: repository ?? FakeAuthRepository(),
      store: store ?? FailingSessionStore(),
    );
    await handle.session.restore();
    return handle;
  }

  /// 已登录运行时：先用替身仓库登录，得到真实的会话状态。
  ///
  /// 这是**唯一**让 `FieldApp` 进入工作区的方式——与真实用户登录走同一条
  /// 代码路径，不存在「测试专用放行」分支。
  static Future<RuntimeHandle> signedInRuntime({
    AuthRepository? repository,
    SessionStore? store,
    SessionUser? user,
  }) async {
    final AuthRepository auth =
        repository ??
        FakeAuthRepository(session: fakeSession(user: user ?? fakeUser()));
    final RuntimeHandle handle = fakeRuntimeHandle(
      endpoint: ClientEndpoint.field,
      repository: auth,
      store: store ?? FailingSessionStore(),
    );
    final AuthLoginOutcome outcome = await handle.session.login(
      username: 'zhangsan',
      password: 'secret',
    );
    if (outcome is! AuthLoginSucceeded) {
      throw StateError('测试替身登录失败：$outcome');
    }
    return handle;
  }

  /// 把 `FieldApp` 包进运行时上下文（生产入口 `fieldAppRoot` 的同构写法）。
  static Widget app(RuntimeHandle handle, {FieldPageSlots? slots}) =>
      RuntimeScope(
        handle: handle,
        child: slots == null ? const FieldApp() : FieldApp(slots: slots),
      );
}
