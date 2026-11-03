import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/login/shared_login_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_subordinate_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_fixtures_v3.dart';
import '../../core/auth/fakes.dart';

import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/annotations/tag_management_page.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_assignee_picker.dart';

import '../calendar/calendar_visual_support.dart';
import '../home/home_audit_support.dart';
import '../ai/ai_test_support.dart';
import '../profile/profile_test_doubles.dart' hide fixedClock;
import '../task_detail/fakes.dart' hide FakeAnnotationRepository;

import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import '../journal/support/journal_test_support.dart';
import '../person_calendar/support/person_calendar_support.dart';
import '../people_entry_support.dart';
import '../personal_top_tasks/fake_personal_top_tasks_repository.dart';
import '../personal_top_tasks/personal_top_tasks_visual_support.dart';

const out = String.fromEnvironment(
  'APP_CAPTURE_OUT',
  defaultValue: '../.ci-artifacts/page-catalog/images',
);

class CatalogOverview implements TaskOverviewRepository {
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewEventType eventType = OverviewEventType.all,
    OverviewPeriod period = OverviewPeriod.all,
  }) async => OverviewPage(
    items: [
      for (final s in TaskStatus.values)
        if (statuses == null || statuses.contains(s))
          OverviewTask(
            id: '${s.index + 1}',
            name: '季度交付任务 ${s.index + 1}',
            status: s,
            deadline: DateTime(2026, 10, 30),
            tags: const [
              TagLabel(1, '自营产品', '#73A985'),
              TagLabel(2, '协作', '#739BC1'),
            ],
            detail: TaskDetailView(
              id: '${s.index + 1}',
              name: '季度交付任务 ${s.index + 1}',
              status: s,
              detail:
                  '已完成打样与排期确认，等待供应商回传大货交期；'
                  '本周同步包装物料与质检节点。',
              startAt: DateTime(2026, 10, 1),
              deadline: DateTime(2026, 10, 30),
              creator: const TaskPerson(id: '2', name: '产品负责人'),
              assignees: const [
                TaskPerson(id: '3', name: '林晓'),
                TaskPerson(id: '4', name: '陈默'),
              ],
              viewerRole: TaskViewerRole.other,
            ),
          ),
    ],
    total: 5,
    last: true,
  );
}

Future<GlobalKey> pumpPage(
  WidgetTester t,
  Widget page,
  bool dark, {
  int? tab,
}) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump();
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  final key = GlobalKey();
  await t.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark() : AppTheme.fieldLight(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          child: Scaffold(
            body: page,
            bottomNavigationBar: tab == null
                ? null
                : NavigationBar(
                    height: 64,
                    selectedIndex: tab,
                    onDestinationSelected: (_) {},
                    destinations: [
                      for (final d in FieldTabRegistry.descriptors)
                        NavigationDestination(
                          icon: PaperIcon(d.glyph, size: d.iconSize),
                          label: d.label,
                        ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  return key;
}

void main() {
  setUpAll(loadNotoSansScForTests);
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('all production app pages $mode', (t) async {
      addTearDown(t.view.reset);
      Future<GlobalKey> shot(String id, Widget page, {int? tab}) async {
        final k = await pumpPage(t, page, dark, tab: tab);
        expect(t.takeException(), isNull, reason: id);
        await captureCalendarPngTo(t, k, out, '$id-$mode.png');
        return k;
      }

      Future<void> capture(GlobalKey k, String id) async {
        for (int i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(t.takeException(), isNull, reason: id);
        await captureCalendarPngTo(t, k, out, '$id-$mode.png');
      }

      await shot(
        '01-login',
        const SharedLoginPage(variant: LoginVariant.field),
      );
      await shot(
        '02-home',
        FieldHomePage(
          repository: readyHomeRepository(),
          clock: TestHomeClock(DateTime(2026, 9, 20)),
        ),
        tab: 0,
      );
      await shot(
        '02-home-tag-colors',
        FieldHomePage(
          repository: readyHomeRepository()
            ..companyTasks = [
              HomeTaskSummary(
                id: 'orange',
                title: '研发交付与联调',
                status: TaskStatus.ongoing,
                dueAt: DateTime(2026, 9, 22),
                tagColorHex: '#FFDAA1',
              ),
              HomeTaskSummary(
                id: 'green',
                title: '跨团队协作',
                status: TaskStatus.ongoing,
                dueAt: DateTime(2026, 9, 23),
                tagColorHex: '#C8E9BC',
              ),
              const HomeTaskSummary(
                id: 'none',
                title: '无标签任务',
                status: TaskStatus.ongoing,
              ),
            ]
            ..related = [
              const HomeTaskSummary(
                id: 'personal',
                title: '个人重点研发任务',
                status: TaskStatus.ongoing,
                tagColorHex: '#FFDAA1',
              ),
            ],
          clock: TestHomeClock(DateTime(2026, 9, 20)),
        ),
        tab: 0,
      );
      final cal = await shot(
        '03-calendar-month',
        FieldCalendarPage(
          repository: FakeCalendarRepository([
            ...monthV3Tasks(),
            ...weekTimeV3Tasks(),
          ]),
          clock: fixedClock(visualDate(2026, 10, 18)),
        ),
        tab: 1,
      );
      final day = visualDate(2026, 10, 15);
      final cell = find.byKey(CalendarKeys.dayCell(day));
      await t.ensureVisible(cell);
      await t.tapAt(t.getRect(cell).topLeft + const Offset(8, 8));
      await capture(cal, '04-calendar-week');
      await t.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await capture(cal, '05-calendar-day');
      await t.tap(find.byTooltip('返回上一页').first);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byTooltip('返回上一页').first);
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.byKey(CalendarKeys.monthTitle));
      await capture(cal, '27-calendar-month-picker');
      final top = await shot(
        '06-personal-top-tasks',
        FieldPersonalTopTasksPage(
          repository: FakePersonalTopTasksRepository(
            saved: tenVisualTasks(),
            candidates: tenVisualTasks(),
          ),
        ),
        tab: 1,
      );
      await t.tap(find.byKey(const Key('personal-top-tasks-edit')));
      await capture(top, '07-personal-top-tasks-edit');
      await t.scrollUntilVisible(
        find.byKey(const Key('personal-top-tasks-add')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.byKey(const Key('personal-top-tasks-add')));
      await capture(top, '28-personal-top-tasks-picker');
      final jr = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: '101',
          businessDate: journalTestBusinessDate,
          body: '完成季度交付方案评审，整理客户反馈并确认后续工作安排。',
          isOwn: true,
        ),
        tasks: [sampleTask('1'), sampleTask('2')],
        history: sampleHistory(),
        subordinates: journalTestSubordinates(),
      );
      Widget journal({DateTime? date}) => FieldJournalPage(
        repository: jr,
        clock: TestJournalClock(journalTestInstant),
        navigator: RecordingJournalNavigator(),
        businessDate: date,
        annotationRepository: FakeAnnotationRepository(),
      );
      await shot('08-journal-calendar', journal(), tab: 2);
      await shot('09-journal-editor', journal(date: journalTestBusinessDate));
      await shot(
        '10-journal-history',
        JournalHistoryPage(
          repository: jr,
          navigator: RecordingJournalNavigator(),
        ),
        tab: 2,
      );
      await shot(
        '11-subordinate-journals',
        JournalSubordinatePage(
          repository: jr,
          navigator: RecordingJournalNavigator(),
        ),
      );
      await shot(
        '12-journal-read',
        JournalReadPage(
          journalId: '101',
          repository: jr,
          clock: TestJournalClock(journalTestInstant),
        ),
      );
      await shot(
        '13-journal-task-picker',
        JournalTaskPickerPage(repository: jr),
      );
      await shot(
        '14-ai-analysis',
        FieldAiPage(
          repository: StubAiAnalysisRepository.returning(
            snapshotWith(report: reportWith()),
          ),
          clock: () => kNow,
        ),
        tab: 3,
      );
      for (final section in ProfileSection.values) {
        await shot(
          '15-profile-${section.name}',
          FieldProfilePage(
            repository: FakeProfileRepository(),
            section: section,
          ),
          tab: 4,
        );
      }
      final repo = FakeTaskDetailRepository(view: buildView(id: '1'));
      await shot(
        '16-task-create',
        FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          initialDate: DateTime(2026, 10, 29, 9),
        ),
      );
      await shot(
        '17-task-overview',
        TaskOverviewPage(repository: CatalogOverview()),
      );
      await shot(
        '18-pending-reviews',
        TaskOverviewPage(
          repository: CatalogOverview(),
          initialStatuses: {TaskStatus.pendingReview, TaskStatus.toBeClosed},
          initialScope: OverviewScope.visible,
          allowScopeChange: true,
        ),
      );
      for (final s in TaskStatus.values) {
        await shot(
          '19-task-${s.name}',
          FieldTaskDetailPage(
            taskId: '1',
            repository: FakeTaskDetailRepository(
              view: buildView(id: '1', status: s),
            ),
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        );
      }
      for (final status in [TaskStatus.pendingReview, TaskStatus.toBeClosed]) {
        final review = await shot(
          '23-review-${status.name}',
          FieldTaskDetailPage(
            taskId: '1',
            repository: FakeTaskDetailRepository(
              view: buildView(
                id: '1',
                status: status,
                viewerRole: TaskViewerRole.strictSuperior,
              ),
            ),
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        );
        await t.scrollUntilVisible(
          find.text('驳回'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await capture(review, '29-review-actions-${status.name}');
      }
      final edit = await shot(
        '24-task-before-edit',
        FieldTaskDetailPage(
          taskId: '1',
          repository: FakeTaskDetailRepository(view: buildView(id: '1')),
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      );
      await t.scrollUntilVisible(
        find.text('编辑任务'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('编辑任务'));
      await capture(edit, '25-task-edit');
      await shot(
        '26-journal-backfill',
        FieldJournalPage(
          repository: FakeJournalRepository(),
          clock: TestJournalClock(journalTestInstant),
          businessDate: journalTestBusinessDate.subtract(
            const Duration(days: 1),
          ),
          annotationRepository: FakeAnnotationRepository(),
        ),
      );
      await shot(
        '30-assignee-picker',
        TaskAssigneePickerSheet(
          directory: FakeAssigneeDirectory(),
          selected: const [],
        ),
      );
      for (final section in HomeSectionId.values) {
        await shot(
          '31-home-expanded-${section.name}',
          HomeExpandedPage(
            section: section,
            repository: readyHomeRepository(),
            clock: TestHomeClock(DateTime(2026, 9, 20)),
          ),
        );
      }
      final tags = await shot(
        '32-tag-management',
        FieldPageDependenciesScope(
          dependencies: FieldPageDependencies(
            session: fakeSession(user: fakeUser(positionName: '创始人')),
          ),
          child: TagManagementPage(repository: FakeAnnotationRepository()),
        ),
      );
      await t.tap(find.text('研发'));
      await capture(tags, '33-tag-editor');
      final people = await shot(
        '20-people-directory',
        PeopleLookupPage(repository: FakePeopleLookupRepository()),
      );
      await t.tap(find.text('研发部'));
      await capture(people, '21-people-department');
      await shot(
        '22-person-calendar',
        FieldPersonCalendarPage(
          personId: '77',
          person: targetPerson,
          calendarRepository: FakeCalendarRepository([
            ...monthV3Tasks(),
            ...weekTimeV3Tasks(),
          ]),
          journalMonthRepository: FakePersonJournalRepository(),
          overviewRepository: FakePersonOverviewRepository(
            overview: sampleOverview(completed: 1, executable: 3),
          ),
          onOpenJournal: (_) {},
          onOpenTask: (_) {},
          clock: fixedClock(targetToday),
        ),
      );
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    });
  }
}
