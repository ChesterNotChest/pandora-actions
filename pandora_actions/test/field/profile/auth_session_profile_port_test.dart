import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/features/profile/profile_controller.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/navigation/auth_session_profile_port.dart';

import '../../core/auth/fakes.dart';
import '../navigation/support/field_auth_harness.dart';
import 'profile_test_doubles.dart';

void main() {
  test('改密后实际会话端口只清本机登录态，不调用 logout', () async {
    final FakeAuthRepository repository = FakeAuthRepository(
      session: fakeSession(
        token: 'password-changed-token',
        user: fakeUser(id: 'u-1', username: 'alice'),
      ),
    );
    final RuntimeHandle runtime = await FieldAuthHarness.signedInRuntime(
      repository: repository,
      user: fakeUser(id: 'u-1', username: 'alice'),
    );
    addTearDown(runtime.dispose);
    final AuthSessionProfilePort port = AuthSessionProfilePort(runtime.session);

    await port.clearLocalSessionAfterPasswordChange();

    expect(runtime.session.state.status, AuthStatus.signedOut);
    expect(runtime.session.state.session, isNull);
    expect(repository.logoutCalls, 0);
  });

  test('改密请求失败时保持真实会话，不调用 logout/clear', () async {
    final FakeAuthRepository auth = FakeAuthRepository(
      session: fakeSession(
        token: 'keep-token',
        user: fakeUser(id: 'u-3', username: 'carol'),
      ),
    );
    final RuntimeHandle runtime = await FieldAuthHarness.signedInRuntime(
      repository: auth,
      user: fakeUser(id: 'u-3', username: 'carol'),
    );
    addTearDown(runtime.dispose);
    final FakeProfileRepository profile = FakeProfileRepository(
      passwordError: const ProfileFailure(
        ProfileFailureKind.unauthenticated,
        message: '当前密码不正确',
      ),
    );
    final FieldProfileController controller = FieldProfileController(
      repository: profile,
      session: AuthSessionProfilePort(runtime.session),
    );
    addTearDown(controller.dispose);

    final bool ok = await controller.changeOwnPassword(
      const ProfilePasswordDraft(
        currentPassword: 'wrong',
        newPassword: 'new-pass',
        confirmPassword: 'new-pass',
      ),
    );

    expect(ok, isFalse);
    expect(runtime.session.isSignedIn, isTrue);
    expect(runtime.session.state.session, isNotNull);
    expect(auth.logoutCalls, 0);
  });
}
