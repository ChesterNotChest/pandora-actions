import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
import 'package:pandora_actions/field/features/annotations/tag_management_page.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';

import '../calendar/calendar_test_support.dart' as calendar;
import '../person_calendar/support/person_calendar_support.dart' as person;
import '../ai/ai_test_support.dart' as ai;
import '../personal_top_tasks/fake_personal_top_tasks_repository.dart' as top;
import '../annotations/annotation_sections_test.dart' as annotations;
import '../../core/auth/fakes.dart' as auth;
import '../profile/profile_test_doubles.dart' as profile;
import '../task_detail/fakes.dart' as detail;
import '../people_entry_support.dart' as people;

import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_page.dart';
import 'package:pandora_actions/field/features/task_overview/task_overview_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../home/home_test_support.dart' as h;
import '../daily_plans/support.dart' as d;
import '../journal/support/journal_test_support.dart' as j;
import '../task_overview/task_overview_page_test.dart' as t;

final previewNow = DateTime.utc(2026, 11, 13, 1);
final previewBoundary = GlobalKey();

class PreviewNotifications extends NotificationRepository {
  final hidden = <int>{};
  final read = <int>{3, 4};
  int writes = 0;
  int loads = 0;
  NotificationInboxFilter filter = NotificationInboxFilter.all;
  NotificationCategory category = NotificationCategory.all;
  List<NotificationItem> get items => List.generate(
    4,
    (i) => NotificationItem(
      id: i + 1,
      title: ['任务审核请求', '你的任务收到了新评论', '任务审核已通过', '任务验收申请已处理'][i],
      summary: [
        '小陈提交了「整理项目需求」',
        '小李：建议补充验收标准。',
        '「更新使用文档」已通过审核',
        '王经理已同意本次验收申请',
      ][i],
      occurredAt: DateTime.now().toUtc().subtract(
        Duration(minutes: [5, 20, 60, 1440][i]),
      ),
      eventType: [
        'TASK_REVIEW_REQUESTED',
        'TASK_COMMENT_CREATED',
        'TASK_REVIEW_APPROVED',
        'TASK_CLOSE_REQUESTED',
      ][i],
      resolution: ['OPEN', 'NOT_REQUIRED', 'APPROVED', 'APPROVED'][i],
      readAt: read.contains(i + 1) ? previewNow : null,
      processorName: i == 3 ? '王经理' : null,
      canVisit: true,
      targetId: 1,
      targetType: 'TASK',
    ),
  ).where((e) => !hidden.contains(e.id)).toList();
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) async {
    loads++;
    this.filter = filter;
    this.category = category;
    return NotificationPageData(
      items
          .where((e) => filter != NotificationInboxFilter.unread || e.unread)
          .toList(),
      true,
    );
  }

  @override
  Future<NotificationItem> detail(int id) async =>
      items.firstWhere((e) => e.id == id);
  @override
  Future<int> unreadCount() async => items.where((e) => e.unread).length;
  @override
  Future<void> markRead(int id) async {
    writes++;
    read.add(id);
  }

  @override
  Future<void> markUnread(int id) async {
    writes++;
    read.remove(id);
  }

  @override
  Future<void> delete(int id) async {
    writes++;
    hidden.add(id);
  }
}

/// 客户路由验收的最小真实数据源：目录和详情可使用生产页面渲染，
/// 其余客户集合返回空页，不复制客户页面自身逻辑。
class PreviewCustomers implements CustomerRepository {
  static const CustomerView view = CustomerView(
    id: 1,
    name: '星河科技',
    type: CustomerType.enterprise,
    address: CustomerProjection('上海市浦东新区'),
  );

  CustomerPage<T> _empty<T>(int page, int size) =>
      CustomerPage<T>(items: <T>[], page: page, size: size, total: 0);

  @override
  int get directoryRevision => 0;

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage<CustomerView>(
    items: view.name.contains(keyword)
        ? <CustomerView>[view]
        : <CustomerView>[],
    page: page,
    size: size,
    total: view.name.contains(keyword) ? 1 : 0,
  );

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async {
    final matches = view.name.contains(keyword)
        ? <CustomerView>[view]
        : <CustomerView>[];
    return CustomerDirectoryPage(
      sections: matches.isEmpty
          ? const []
          : const [
              CustomerDirectorySection(key: 'X', count: 1, firstOffset: 0),
            ],
      result: CustomerPage(
        items: matches.skip(page * size).take(size).toList(),
        page: page,
        size: size,
        total: matches.length,
      ),
    );
  }

  @override
  Future<CustomerView> loadCustomer(int id) async => view;

  @override
  Future<CustomerView> createCustomer(CustomerInput input) async => view;

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) async =>
      view;

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => _empty(page, size);

  @override
  Future<void> createCustomerLiaison(
    int customerId, {
    required DateTime liaisonAt,
    required String content,
  }) async {}

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) async => throw StateError('预览数据中没有对接记录');

  @override
  Future<CustomerLiaison> loadCustomerLiaison(
    int customerId,
    int liaisonId,
  ) async => throw UnimplementedError();

  @override
  Future<CustomerLiaison> reviewCustomerLiaison(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  }) async => throw UnimplementedError();

  @override
  Future<CustomerPage<CustomerUser>> listCustomerUsers(
    int customerId, {
    required int page,
    required int size,
  }) async => _empty(page, size);

  @override
  Future<void> createCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    DateTime? revokeAt,
  }) async {}

  @override
  Future<void> setCustomerUser(
    int customerId,
    int userId,
    CustomerUserAccess access, {
    required bool keepRevokeAt,
    DateTime? revokeAt,
  }) async {}

  @override
  Future<void> removeCustomerUser(int customerId, int userId) async {}

  @override
  Future<CustomerPage<CustomerView>> listTaskCandidates(
    int taskId, {
    required String keyword,
    required int page,
    required int size,
  }) async => _empty(page, size);

  @override
  Future<CustomerPage<CustomerView>> listTaskCreateCandidates({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage<CustomerView>(
    items: view.name.contains(keyword)
        ? <CustomerView>[view]
        : <CustomerView>[],
    page: page,
    size: size,
    total: view.name.contains(keyword) ? 1 : 0,
  );

  @override
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  }) async => _empty(page, size);

  @override
  Future<void> bindTaskCustomer(int taskId, int customerId) async {}

  @override
  Future<void> unbindTaskCustomer(int taskId, int customerId) async {}
}

class PreviewFixture {
  PreviewFixture({this.completePersonPreview = false});
  final bool completePersonPreview;
  final customers = PreviewCustomers();
  final personJournals = person.FakePersonJournalRepository(
    months: {
      DateTime.utc(2026, 11): [
        person.targetJournal(
          '501',
          DateTime.utc(2026, 11, 12),
          preview: '完成接口联调，整理下周计划。',
        ),
      ],
    },
  );
  final personOverview = person.FakePersonOverviewRepository();
  final calendarRepo = calendar.FakeCalendarRepository();
  final aiRepo = ai.StubAiAnalysisRepository.returning(ai.snapshotWith());
  final topRepo = top.FakePersonalTopTasksRepository();
  final annotationRepo = annotations.FakeAnnotations();
  final runtime = auth.fakeRuntimeHandle();
  final profileRepo = profile.FakeProfileRepository();
  final detailRepo = detail.FakeTaskDetailRepository(view: detail.buildView());
  final peopleRepo = people.FakePeopleLookupRepository();
  final notifications = PreviewNotifications();
  final home = h.TestHomeRepository()
    ..goals = [
      const HomeGoalSummary(id: 'g1', text: '完善产品体验'),
      const HomeGoalSummary(id: 'g2', text: '让协作更轻松'),
    ]
    ..companyTasks = [
      HomeTaskSummary(
        id: '1',
        title: '整理项目需求',
        status: TaskStatus.ongoing,
        dueAt: DateTime.utc(2026, 11, 16),
      ),
      HomeTaskSummary(
        id: '2',
        title: '准备周会材料',
        status: TaskStatus.pendingReview,
        dueAt: DateTime.utc(2026, 11, 17),
      ),
    ];
  final daily = d.FakeDailyPlansRepository(
    plans: [
      d.testPlan(1, DateTime.utc(2026, 11, 13, 9), content: '上午梳理项目需求'),
      d.testPlan(2, DateTime.utc(2026, 11, 13, 14), content: '下午完成接口联调'),
    ],
  );
  final journal = j.FakeJournalRepository(
    entries: [
      j.sampleEntry(
        id: 'j1',
        businessDate: DateTime.utc(2026, 11, 12),
        body: '梳理任务流程，更新项目文档。',
        isOwn: true,
      ),
    ],
    history: [
      j.sampleSummary(
        'j1',
        DateTime.utc(2026, 11, 13),
        preview: '完成接口联调，整理待办事项。',
      ),
      j.sampleSummary(
        'j2',
        DateTime.utc(2026, 11, 12),
        preview: '梳理任务流程，更新项目文档。',
      ),
    ],
  );
  final tasks = t.Repo()
    ..read = (_) async => OverviewPage(
      items: [t.item('1'), t.pendingItem('2'), t.item('3')],
      total: 3,
      last: true,
    );
  final deps = FieldPageDependencies(
    session: h.testAuthSession(h.testUser(name: '小林')),
    businessTime: d.testBusinessTime,
  );
  Widget page(String name) => switch (name) {
    'home' => FieldHomePage(
      repository: home,
      dailyPlansRepository: daily,
      clock: h.TestHomeClock(previewNow),
      businessTime: d.testBusinessTime,
      sessionKey: 'preview',
      notificationRepository: notifications,
    ),
    'journal' => FieldJournalPage(
      repository: journal,
      clock: j.TestJournalClock(previewNow),
    ),
    'tasks' => TaskOverviewPage(repository: tasks),
    'notifications' => NotificationListPage(repository: notifications),
    'login' => const SharedLoginPage(variant: LoginVariant.field),
    'login-ready' => SharedLoginPage(
      variant: LoginVariant.field,
      sessionController: runtime.session,
    ),
    'profile' => FieldProfilePage(
      repository: profileRepo,
      session: profile.FakeProfileSession(),
    ),
    'detail' => FieldTaskDetailPage(taskId: 't1', repository: detailRepo),
    'people' => PeopleLookupPage(repository: peopleRepo, selectionMode: true),
    'journal-editor' => JournalEditorPage(
      repository: journal,
      clock: j.TestJournalClock(previewNow),
      businessDate: DateTime.utc(2026, 11, 13),
    ),
    'journal-read' => JournalReadPage(
      journalId: 'j1',
      repository: journal,
      clock: j.TestJournalClock(previewNow),
    ),
    'journal-picker' => JournalTaskPickerPage(repository: journal),
    'home-goals' => HomeExpandedPage(
      section: HomeSectionId.companyGoals,
      repository: home,
    ),
    'home-tasks' => HomeExpandedPage(
      section: HomeSectionId.companyTasks,
      repository: home,
    ),
    'tags' => TagManagementPage(repository: annotationRepo),
    'task-create' => FieldTaskCreatePage(
      repository: detailRepo,
      assigneeDirectory: peopleRepo,
    ),
    _ => throw ArgumentError(name),
  };
  FieldDataSources get sources => FieldDataSources(
    homeRepository: home,
    calendarRepository: calendarRepo,
    personCalendarRepository: completePersonPreview
        ? (_) => calendarRepo
        : null,
    personJournalMonthRepository: completePersonPreview ? personJournals : null,
    personCalendarOverviewRepository: completePersonPreview
        ? personOverview
        : null,
    dailyPlansRepository: daily,
    journalRepository: journal,
    personalTopTasksRepository: topRepo,
    taskDetailRepository: detailRepo,
    assigneeDirectory: peopleRepo,
    aiRepository: aiRepo,
    profileRepository: profileRepo,
    annotationRepository: annotationRepo,
    peopleLookupRepository: peopleRepo,
    notificationRepository: notifications,
    taskOverviewRepository: tasks,
    customerRepository: customers,
  );
  void dispose() {
    notifications.dispose();
    runtime.dispose();
  }
}

Future<void> pumpPreview(
  WidgetTester tester,
  PreviewFixture fixture,
  String name, {
  ThemeData? theme,
  Size size = const Size(390, 844),
  double scale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.runAsync(() async {
    final loader = FontLoader(AppTheme.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme:
          theme ??
          (brightness == Brightness.dark
              ? AppTheme.dark()
              : AppTheme.fieldLight()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24, bottom: 16),
          viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
        ),
        child: child!,
      ),
      home: RepaintBoundary(
        key: previewBoundary,
        child: FieldPageDependenciesScope(
          dependencies: fixture.deps,
          child: Scaffold(
            body: fixture.page(name),
            bottomNavigationBar:
                name == 'home' || name == 'journal' || name == 'profile'
                ? NavigationBar(
                    height: 64,
                    selectedIndex: name == 'journal'
                        ? 2
                        : name == 'profile'
                        ? 4
                        : 0,
                    onDestinationSelected: (_) {},
                    destinations: FieldTabRegistry.descriptors
                        .map(
                          (e) => NavigationDestination(
                            icon: PaperIcon(e.glyph),
                            selectedIcon: PaperIcon(
                              e.glyph,
                              color: theme?.extension<CheerfulSkin>()?.navInk,
                              fill: theme?.extension<CheerfulSkin>() == null
                                  ? null
                                  : theme!.extension<AppColors>()!.sky,
                            ),
                            label: e.label,
                          ),
                        )
                        .toList(),
                  )
                : null,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> savePreview(
  WidgetTester tester,
  String name, {
  String folder = 'current',
}) async {
  await tester.pump(const Duration(milliseconds: 100));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(previewBoundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('../outputs/style-review/$folder/$name.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
