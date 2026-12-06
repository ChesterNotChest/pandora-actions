import 'package:chopper/chopper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../core/auth/fakes.dart';
import 'calendar/calendar_test_support.dart';
import 'person_calendar/support/person_calendar_support.dart';

/// 正式人员入口测试用的只读替身；不访问网络，也不提供选择/写入能力。
class FakePeopleLookupRepository implements PeopleLookupRepository {
  int loads = 0;
  int invalidations = 0;

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    loads++;
    if (location.level == PeopleLookupLevel.root && keyword.trim().isEmpty) {
      return const <PeopleLookupRow>[
        PeopleLookupRow.group(
          label: '研发部',
          subtitle: '查看团队和部门全部人员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.department,
            id: 'd1',
            label: '研发部',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.department) {
      final String query = keyword.trim();
      if (query.isEmpty || targetPerson.name.contains(query)) {
        return <PeopleLookupRow>[PeopleLookupRow.person(targetPerson)];
      }
    }
    return const <PeopleLookupRow>[];
  }

  @override
  void invalidate() {
    invalidations++;
  }
}

/// 不发起真实请求的 FieldApi；仅用于构造共享数据源，不参与入口测试的读取。
class NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => null;

  @override
  String? get currentUserId => '7';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(
      gen.Openapi client,
      String? authorization,
    )
    request,
  ) {
    throw StateError('人员入口测试不得访问真实 FieldApi');
  }

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?) request,
  }) => throw StateError('人员入口测试不得访问真实 FieldApi');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(gen.Openapi, String?, String?)
    request,
  }) => throw StateError('人员入口测试不得访问真实 FieldApi');
}

/// 已登录依赖 + 共享只读人员数据源；供 journal/calendar 两个正式入口共用。
class PeopleEntryFixture {
  PeopleEntryFixture({
    required this.runtime,
    required this.dependencies,
    required this.repository,
    required this.personTasks,
    required this.personJournals,
    required this.personOverview,
  });

  final RuntimeHandle runtime;
  final FieldPageDependencies dependencies;
  final FakePeopleLookupRepository repository;

  /// 目标人员视图的替身；测试可修改 failure 覆盖拒绝分支。
  final FakeCalendarRepository personTasks;
  final FakePersonJournalRepository personJournals;
  final FakePersonOverviewRepository personOverview;

  AuthSessionController get session => runtime.session;
}

Future<PeopleEntryFixture> peopleEntryFixture() async {
  final session = fakeSession(user: fakeUser(id: '7'));
  final RuntimeHandle runtime = fakeRuntimeHandle(
    repository: FakeAuthRepository(session: session),
    store: FailingSessionStore(initial: session),
  );
  addTearDown(runtime.dispose);
  await runtime.session.restore();

  final FakePeopleLookupRepository people = FakePeopleLookupRepository();
  final FakeCalendarRepository personTasks = FakeCalendarRepository();
  final FakePersonJournalRepository personJournals =
      FakePersonJournalRepository();
  final FakePersonOverviewRepository personOverview =
      FakePersonOverviewRepository();
  final FieldDataSources base = FieldDataSources.fromApi(NoCallFieldApi());
  final FieldDataSources sources = FieldDataSources(
    homeRepository: base.homeRepository,
    taskOverviewRepository: base.taskOverviewRepository,
    calendarRepository: base.calendarRepository,
    personCalendarRepository: (String personId) => personTasks,
    journalRepository: base.journalRepository,
    personJournalMonthRepository: personJournals,
    personCalendarOverviewRepository: personOverview,
    personalTopTasksRepository: base.personalTopTasksRepository,
    taskDetailRepository: base.taskDetailRepository,
    assigneeDirectory: base.assigneeDirectory,
    aiRepository: base.aiRepository,
    profileRepository: base.profileRepository,
    annotationRepository: base.annotationRepository,
    peopleLookupRepository: people,
  );
  return PeopleEntryFixture(
    runtime: runtime,
    dependencies: FieldPageDependencies.fromRuntime(
      sessionController: runtime.session,
      dataSources: sources,
    ),
    repository: people,
    personTasks: personTasks,
    personJournals: personJournals,
    personOverview: personOverview,
  );
}
