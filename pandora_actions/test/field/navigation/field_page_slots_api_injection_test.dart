import 'package:chopper/chopper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import 'support/field_auth_harness.dart';

/// 只用于装配断言；任何请求调用都失败，确保本测试不访问网络。
class _NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => 'Bearer test-token';

  @override
  String? get currentUserId => '42';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('no network in wiring test');
}

void main() {
  test('生产 FieldPageSlots 把真实适配器注入每个默认页面', () {
    final FieldDataSources sources = FieldDataSources.fromApi(
      _NoCallFieldApi(),
    );
    final FieldPageDependencies dependencies = FieldPageDependencies(
      dataSources: sources,
    );
    const FieldPageSlots slots = FieldPageSlots();

    final FieldHomePage home = slots.buildHome(dependencies) as FieldHomePage;
    expect(home.repository, same(sources.homeRepository));

    final FieldCalendarPage calendar =
        slots.buildCalendar(dependencies) as FieldCalendarPage;
    expect(calendar.repository, same(sources.calendarRepository));

    final FieldJournalPage journal =
        slots.buildJournal(dependencies) as FieldJournalPage;
    expect(journal.repository, same(sources.journalRepository));

    final FieldPersonalTopTasksPage top =
        slots.buildPersonalTopTasks(dependencies) as FieldPersonalTopTasksPage;
    expect(top.repository, same(sources.personalTopTasksRepository));

    final JournalHistoryPage history =
        slots.buildJournalHistory(dependencies) as JournalHistoryPage;
    expect(history.repository, same(sources.journalRepository));

    final JournalDetailPage detail =
        slots.buildJournalHistoryDetail(dependencies, '9') as JournalDetailPage;
    expect(detail.repository, same(sources.journalRepository));

    final FieldAiPage ai = slots.buildAi(dependencies) as FieldAiPage;
    expect(ai.repository, same(sources.aiRepository));

    final FieldProfilePage profile =
        slots.buildProfile(dependencies) as FieldProfilePage;
    expect(profile.repository, same(sources.profileRepository));
    expect(profile.session, same(dependencies.profileSession));

    final FieldTaskDetailPage task =
        slots.buildTaskDetail(dependencies, '55') as FieldTaskDetailPage;
    expect(task.repository, same(sources.taskDetailRepository));
    expect(task.assigneeDirectory, same(sources.assigneeDirectory));
  });

  testWidgets('FieldApp 把注入的真实适配器集交给生产路由页面', (tester) async {
    final FieldDataSources sources = FieldDataSources.fromApi(
      _NoCallFieldApi(),
    );
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);

    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(dataSources: sources),
      ),
    );
    await tester.pumpAndSettle();

    final FieldHomePage home = tester.widget<FieldHomePage>(
      find.byType(FieldHomePage, skipOffstage: false),
    );
    expect(home.repository, same(sources.homeRepository));
  });
}
