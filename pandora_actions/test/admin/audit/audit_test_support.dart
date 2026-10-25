import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_repository.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';

/// 固定业务时刻：UTC 2026-10-25 04:00，即东八区 2026-10-25 12:00。
DateTime auditClock() => DateTime.utc(2026, 10, 25, 4);

const BusinessTime auditBusinessTime = BusinessTime.defaults;

/// 测试替身：记录每次查询，可注入响应或挂起 Future。
class FakeAdminAuditRepository implements AdminAuditRepository {
  FakeAdminAuditRepository({this.handler});

  Future<AuditPage> Function(AuditQuery query)? handler;

  final List<AuditQuery> queries = <AuditQuery>[];
  bool closed = false;

  int get callCount => queries.length;

  AuditQuery get lastQuery => queries.last;

  @override
  Future<AuditPage> fetch(AuditQuery query) {
    queries.add(query);
    final Future<AuditPage> Function(AuditQuery)? route = handler;
    if (route != null) return route(query);
    return Future<AuditPage>.value(
      AuditPage(
        items: const <AuditEntry>[],
        page: query.page,
        size: query.size,
        total: 0,
        last: true,
      ),
    );
  }

  @override
  void close() {
    closed = true;
  }
}

AuditPage auditPageOf(
  List<AuditEntry> items, {
  int page = 0,
  int size = 20,
  int? total,
  bool last = true,
}) {
  return AuditPage(
    items: List<AuditEntry>.unmodifiable(items),
    page: page,
    size: size,
    total: total ?? items.length,
    last: last,
  );
}

AuditEntry passwordResetEntry({
  String id = '1',
  String actorName = '管理员甲',
  String actorPosition = '管理员',
}) {
  return AuditEntry(
    id: id,
    occurredAt: DateTime.utc(2026, 10, 25, 2, 15),
    actorUserId: '7',
    actorName: actorName,
    actorPosition: actorPosition,
    actionCode: AuditAction.userPasswordReset.code,
    targetTypeCode: AuditTargetType.user.code,
    targetId: '42',
  );
}

AuditEntry membershipEntry() => AuditEntry(
  id: '2',
  occurredAt: DateTime.utc(2026, 10, 24, 9, 30),
  actorUserId: '8',
  actorName: '团队长乙',
  actorPosition: '团队长',
  actionCode: AuditAction.departmentMemberAdd.code,
  targetTypeCode: AuditTargetType.department.code,
  targetId: '5',
  relatedTypeCode: AuditRelatedType.user.code,
  relatedId: '42',
);

AuditEntry tagRelationEntry() => AuditEntry(
  id: '3',
  occurredAt: DateTime.utc(2026, 10, 23, 1, 5),
  actorUserId: '9',
  actorName: '员工丙',
  actorPosition: '员工',
  actionCode: AuditAction.tagTargetAdd.code,
  targetTypeCode: AuditTargetType.task.code,
  targetId: '9',
  relatedTypeCode: AuditRelatedType.tag.code,
  relatedId: '3',
);

AuditEntry commentEntry() => AuditEntry(
  id: '4',
  occurredAt: DateTime.utc(2026, 10, 22, 6, 40),
  actorUserId: '10',
  actorName: '员工丁',
  actorPosition: '员工',
  actionCode: AuditAction.commentCreate.code,
  targetTypeCode: AuditTargetType.comment.code,
  targetId: '11',
  relatedTypeCode: AuditRelatedType.journal.code,
  relatedId: '8',
);

Widget auditPageHarness({
  required AdminAuditRepository repository,
  VoidCallback? onBack,
  Brightness brightness = Brightness.light,
  DateTime Function()? clock,
  BusinessTime businessTime = auditBusinessTime,
  int pageSize = AuditQuery.defaultPageSize,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    home: AdminAuditPage(
      repository: repository,
      onBack: onBack,
      clock: clock ?? auditClock,
      businessTime: businessTime,
      pageSize: pageSize,
    ),
  );
}

Future<void> pumpAuditPage(
  WidgetTester tester, {
  required AdminAuditRepository repository,
  VoidCallback? onBack,
  Brightness brightness = Brightness.light,
  Size viewport = const Size(1280, 900),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    auditPageHarness(
      repository: repository,
      onBack: onBack,
      brightness: brightness,
    ),
  );
  await tester.pumpAndSettle();
}

/// 推进微任务，不依赖动画。
Future<void> settleAuditMicrotasks() => Future<void>.delayed(Duration.zero);
