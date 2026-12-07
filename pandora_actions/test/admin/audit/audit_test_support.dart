import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/features/audit/audit_repository.dart';
import 'package:pandora_actions/admin/features/audit/audit_stats_models.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';

/// 固定业务时刻：UTC 2026-10-25 04:00，即东八区 2026-10-25 12:00。
DateTime auditClock() => DateTime.utc(2026, 10, 25, 4);

/// 统计测试常用业务日：2026-10-28（周三），窗口含未来四天。
DateTime auditStatsAsOf() => DateTime.utc(2026, 10, 28);

const BusinessTime auditBusinessTime = BusinessTime.defaults;

bool _auditNotoLoaded = false;

/// 载入产物内嵌的 NotoSansSC，让日期等宽度断言按生产字体而不是测试替身
/// Ahem 计算；每个测试文件调用一次即可。
Future<void> loadAuditNotoFont() async {
  if (_auditNotoLoaded) return;
  final File font = File(
    '${Directory.current.path}${Platform.pathSeparator}assets'
    '${Platform.pathSeparator}fonts'
    '${Platform.pathSeparator}NotoSansSC-VF.ttf',
  );
  if (!font.existsSync()) {
    throw StateError('找不到内嵌字体：${font.path}');
  }
  final Uint8List bytes = font.readAsBytesSync();
  final FontLoader loader = FontLoader(AppTheme.fontFamily)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  _auditNotoLoaded = true;
}

/// 测试替身：记录每次查询，可注入列表/统计响应或挂起 Future。
class FakeAdminAuditRepository implements AdminAuditRepository {
  FakeAdminAuditRepository({this.handler, this.statsHandler});

  Future<AuditPage> Function(AuditQuery query)? handler;
  Future<AuditStats> Function()? statsHandler;

  final List<AuditQuery> queries = <AuditQuery>[];
  int statsCalls = 0;
  bool closed = false;

  int get callCount => queries.length;

  AuditQuery get lastQuery => queries.last;

  @override
  Future<AuditPage> fetch(AuditQuery query) {
    queries.add(query);
    final Future<AuditPage> Function(AuditQuery)? route = handler;
    if (route != null) {
      return route(query).then((result) {
        if (result.items.length <= query.size) return result;
        final start = query.page * query.size;
        return AuditPage(
          items: result.items.skip(start).take(query.size).toList(),
          page: query.page,
          size: query.size,
          total: result.total,
          last: start + query.size >= result.total,
        );
      });
    }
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
  Future<AuditStats> fetchStats() {
    statsCalls += 1;
    final Future<AuditStats> Function()? route = statsHandler;
    if (route != null) return route();
    return Future<AuditStats>.value(auditZeroStats());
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

/// 全零统计窗口；默认业务日 2026-10-25（周日），窗口 2025-10-20..2026-10-25。
AuditStats auditZeroStats({DateTime? asOf}) {
  final DateTime anchor = asOf ?? auditClockBusinessDate();
  final DateTime monday = anchor.subtract(
    Duration(days: anchor.weekday - DateTime.monday),
  );
  final DateTime windowStart = monday.subtract(
    const Duration(days: 7 * (AuditStats.windowWeeks - 1)),
  );
  final DateTime windowEnd = monday.add(const Duration(days: 6));
  final List<AuditDayCount> days = <AuditDayCount>[
    for (int index = 0; index < AuditStats.windowDays; index++)
      AuditDayCount(
        date: windowStart.add(Duration(days: index)),
        success: 0,
        failed: 0,
        total: 0,
        future: windowStart.add(Duration(days: index)).isAfter(anchor),
      ),
  ];
  return AuditStats(
    windowStart: windowStart,
    windowEnd: windowEnd,
    asOf: anchor,
    total: 0,
    succeeded: 0,
    failed: 0,
    days: List<AuditDayCount>.unmodifiable(days),
  );
}

/// 用指定日期的计数构造统计；未指定的日期为 0。
AuditStats auditStatsWith(
  Map<String, ({int success, int failed})> counts, {
  DateTime? asOf,
}) {
  final AuditStats zero = auditZeroStats(asOf: asOf);
  final List<AuditDayCount> days = <AuditDayCount>[];
  int total = 0;
  int succeeded = 0;
  int failed = 0;
  for (final AuditDayCount day in zero.days) {
    final ({int success, int failed})? count =
        counts[AuditStats.dateKey(day.date)];
    final int daySuccess = count?.success ?? 0;
    final int dayFailed = count?.failed ?? 0;
    total += daySuccess + dayFailed;
    succeeded += daySuccess;
    failed += dayFailed;
    days.add(
      AuditDayCount(
        date: day.date,
        success: daySuccess,
        failed: dayFailed,
        total: daySuccess + dayFailed,
        future: day.future,
      ),
    );
  }
  return AuditStats(
    windowStart: zero.windowStart,
    windowEnd: zero.windowEnd,
    asOf: zero.asOf,
    total: total,
    succeeded: succeeded,
    failed: failed,
    days: List<AuditDayCount>.unmodifiable(days),
  );
}

DateTime auditClockBusinessDate() =>
    auditBusinessTime.dateOfInstant(auditClock());

/// 供真实 HTTP mock 使用的全零统计响应 JSON。
Map<String, Object?> auditStatsJson({DateTime? asOf}) {
  final AuditStats stats = auditZeroStats(asOf: asOf);
  return <String, Object?>{
    'success': true,
    'data': <String, Object?>{
      'windowStart': AuditStats.dateKey(stats.windowStart),
      'windowEnd': AuditStats.dateKey(stats.windowEnd),
      'asOf': AuditStats.dateKey(stats.asOf),
      'total': stats.total,
      'succeeded': stats.succeeded,
      'failed': stats.failed,
      'days': <Object?>[
        for (final AuditDayCount day in stats.days)
          <String, Object?>{
            'date': AuditStats.dateKey(day.date),
            'success': day.success,
            'failed': day.failed,
            'total': day.total,
            'future': day.future,
          },
      ],
    },
    'error': null,
  };
}

AuditEntry passwordResetEntry({
  String id = '1',
  String actorName = '管理员甲',
  String actorPosition = '管理员',
  bool success = true,
  String? errorCode,
  String? errorReason,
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
    success: success,
    errorCode: errorCode,
    errorReason: errorReason,
    beforeJson: <String, dynamic>{
      'username': 'reset.user',
      'status': 'ENABLED',
    },
    // 口令没有可读的新状态：after 为空，页面按触发式操作展示。
    afterJson: null,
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
  beforeJson: <String, dynamic>{
    'scope': 'DEPARTMENT',
    'scopeId': 5,
    'memberId': 42,
    'memberRole': 'MEMBER',
    'selected': false,
  },
  afterJson: <String, dynamic>{
    'scope': 'DEPARTMENT',
    'scopeId': 5,
    'memberId': 42,
    'memberRole': 'MEMBER',
    'selected': true,
  },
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
  beforeJson: <String, dynamic>{'tagName': '重点客户', 'selected': false},
  afterJson: <String, dynamic>{'tagName': '重点客户', 'selected': true},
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
  beforeJson: const <String, dynamic>{},
  afterJson: <String, dynamic>{
    'commentId': 11,
    'contentSummary': '确认了本周的进度',
    'targetType': 'JOURNAL',
    'targetId': 8,
  },
);

/// 失败创建：服务端尚无业务 id，targetId 必须保持 null，页面只显示目标类型。
AuditEntry failedCreateEntry() => AuditEntry(
  id: '5',
  occurredAt: DateTime.utc(2026, 10, 24, 8, 10),
  actorUserId: '7',
  actorName: '管理员甲',
  actorPosition: '管理员',
  actionCode: AuditAction.userCreate.code,
  targetTypeCode: AuditTargetType.user.code,
  targetId: null,
  success: false,
  errorCode: 'VALIDATION_FAILED',
  errorReason: '提交内容未通过校验',
  beforeJson: <String, dynamic>{'username': 'new.user'},
  afterJson: null,
);

AuditEntry taskUpdateEntry() => AuditEntry(
  id: '6',
  occurredAt: DateTime.utc(2026, 10, 23, 7, 20),
  actorUserId: '7',
  actorName: '管理员甲',
  actorPosition: '管理员',
  actionCode: AuditAction.taskUpdate.code,
  targetTypeCode: AuditTargetType.task.code,
  targetId: '9',
  beforeJson: <String, dynamic>{'name': '完成季度复盘', 'status': 'IN_PROGRESS'},
  afterJson: <String, dynamic>{'name': '完成季度复盘', 'status': 'PENDING_REVIEW'},
);

AuditEntry truncatedEntry() => AuditEntry(
  id: '7',
  occurredAt: DateTime.utc(2026, 10, 22, 5, 50),
  actorUserId: '9',
  actorName: '员工丙',
  actorPosition: '员工',
  actionCode: AuditAction.journalUpdate.code,
  targetTypeCode: AuditTargetType.journal.code,
  targetId: '8',
  beforeJson: <String, dynamic>{'contentSummary': '这是被截断前的摘要'},
  afterJson: <String, dynamic>{'contentSummary': '这是截断后的摘要'},
  beforeTruncated: true,
  afterTruncated: true,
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
  bool adminDensity = false,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = auditPageHarness(
    repository: repository,
    onBack: onBack,
    brightness: brightness,
  );
  await tester.pumpWidget(
    adminDensity
        ? PaperDensityScope(density: const PaperDensity(), child: app)
        : app,
  );
  await tester.pumpAndSettle();
}

/// 推进微任务，不依赖动画。
Future<void> settleAuditMicrotasks() => Future<void>.delayed(Duration.zero);
