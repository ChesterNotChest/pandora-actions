import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';

import 'support/field_auth_harness.dart';

/// 登录 A/B 会返回不同 identity 与 token；刷新只改展示名，不改 token/身份。
class _TwoUserAuthRepository implements AuthRepository {
  int _sequence = 0;

  @override
  ClientEndpoint get endpoint => ClientEndpoint.field;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    _sequence++;
    final String id = username.toUpperCase();
    return AuthSession(
      endpoint: endpoint,
      token: 'token-$username-$_sequence',
      user: SessionUser(
        id: id,
        username: username,
        displayName: '用户 $username',
        positionName: '员工',
      ),
      issuedAt: DateTime.utc(2026, 10, 18, 1),
      expiresAt: DateTime.utc(2026, 10, 19, 1),
    );
  }

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  Future<AuthSession> refreshSession(AuthSession session) async {
    return session.copyWith(
      user: session.user.copyWith(displayName: '校验后的 ${session.user.id}'),
    );
  }
}

class _NoCallFieldApi implements FieldApi {
  const _NoCallFieldApi(this.currentUserId);

  @override
  final String? currentUserId;

  @override
  String? get authorization => 'Bearer test';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('wiring test must not access network');

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?) request,
  }) => throw StateError('wiring test must not access network');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?, String?)
    request,
  }) => throw StateError('wiring test must not access network');
}

class _SessionProbe extends StatefulWidget {
  const _SessionProbe({
    required this.user,
    required this.dataSources,
    required this.onInit,
  });

  final SessionUser? user;
  final FieldDataSources? dataSources;
  final void Function(_SessionProbeState state) onInit;

  @override
  State<_SessionProbe> createState() => _SessionProbeState();
}

class _SessionProbeState extends State<_SessionProbe> {
  final TextEditingController _draft = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.onInit(this);
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: <Widget>[
          Text('identity:${widget.user?.id ?? '-'}'),
          Text('name:${widget.user?.displayName ?? '-'}'),
          TextField(controller: _draft),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('A 退出后 B 登录重建生产 scope/页面/适配器缓存；普通校验不清草稿', (
    WidgetTester tester,
  ) async {
    final _TwoUserAuthRepository auth = _TwoUserAuthRepository();
    final RuntimeHandle runtime = await FieldAuthHarness.signedOutRuntime(
      repository: auth,
    );
    addTearDown(runtime.dispose);

    final List<FieldDataSources> created = <FieldDataSources>[];
    final List<_SessionProbeState> probes = <_SessionProbeState>[];

    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          dataSourcesFactory: (RuntimeHandle _) {
            final FieldDataSources sources = FieldDataSources.fromApi(
              _NoCallFieldApi(runtime.session.user?.id),
            );
            created.add(sources);
            return sources;
          },
          slots: FieldPageSlots(
            home: (FieldPageDependencies context) => _SessionProbe(
              user: context.user,
              dataSources: context.dataSources,
              onInit: probes.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(created, isEmpty);
    expect(probes, isEmpty);

    await runtime.session.login(username: 'a', password: 'secret');
    await tester.pumpAndSettle();

    expect(created, hasLength(1));
    expect(probes, hasLength(1));
    final FieldDataSources sourcesA = created.single;
    final ProfileRepository profileA = sourcesA.profileRepository;
    final _SessionProbeState stateA = probes.single;
    expect(find.text('identity:A'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'draft-A');

    await runtime.session.logout();
    await tester.pumpAndSettle();
    expect(find.text('identity:A'), findsNothing);
    expect(created, hasLength(1));

    await runtime.session.login(username: 'b', password: 'secret');
    await tester.pumpAndSettle();

    expect(created, hasLength(2));
    expect(probes, hasLength(2));
    expect(identical(created[1], sourcesA), isFalse);
    expect(identical(created[1].profileRepository, profileA), isFalse);
    expect(identical(probes[1], stateA), isFalse);
    expect(find.text('identity:B'), findsOneWidget);

    final _SessionProbeState stateB = probes[1];
    await tester.enterText(find.byType(TextField), 'draft-B');
    final AuthValidationOutcome validation = await runtime.session
        .validateSession();
    expect(validation, isA<AuthValidationValid>());
    await tester.pumpAndSettle();

    // 同一 token/identity 的普通校验（仅显示名变化）不得重建数据源或页面。
    expect(created, hasLength(2));
    expect(probes, hasLength(2));
    expect(identical(probes.last, stateB), isTrue);
    expect(find.text('draft-B'), findsOneWidget);
    expect(identical(created[1].profileRepository, profileA), isFalse);
  });
}
