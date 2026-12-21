import 'dart:io';

import 'package:pandora_actions/core/theme/visual_brightness.dart';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal/goal_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_shell.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';

import '../goal/fake_goal_repository.dart';
import '../home/fake_admin_home_repository.dart';

/// 生产 Widget 渲染审计夹具。只用于 `test/admin/**`，不进入生产代码。
///
/// 目标：
/// - 用真实 `AdminShell`（导航 + 工作区）承载真实页面；
/// - 以 1024×768 / 1366×768、字号 1.0 / 1.3 渲染；
/// - 内嵌 NotoSansSC 真正参与排版，中文宽度与生产一致；
/// - 把截图写到 `.cache/ui-audit/fixes/web/`，供人工复核。

const List<Size> auditViewports = <Size>[Size(1024, 768), Size(1366, 768)];

const List<double> auditTextScales = <double>[1.0, 1.3];

String viewportToken(Size size) =>
    '${size.width.toInt()}x${size.height.toInt()}';

String scaleToken(double scale) => 'scale-${scale.toStringAsFixed(1)}';

/// 输出根目录（仓库根 `.cache/ui-audit/fixes/web`，保留历史截图）。
Directory auditOutputDirectory() =>
    _repoCacheDirectory(<String>['ui-audit', 'fixes', 'web']);

/// 本轮最终审计输出目录（仓库根 `.cache/ui-audit/web-final`）。
///
/// 新截图写这里，历史 `fixes/web` 截图保持不动。
Directory auditFinalOutputDirectory() =>
    _repoCacheDirectory(<String>['ui-audit', 'web-final']);

Directory _repoCacheDirectory(List<String> segments) {
  final Directory packageRoot = Directory.current;
  final Directory repoRoot = packageRoot.parent.path.endsWith('pandora-actions')
      ? packageRoot.parent
      : packageRoot;
  final Directory output = Directory(
    <String>[repoRoot.path, '.cache', ...segments].join(Platform.pathSeparator),
  );
  output.createSync(recursive: true);
  return output;
}

bool _fontLoaded = false;

File _materialIconsFont() {
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final List<String> candidates = <String>[
    if (flutterRoot != null && flutterRoot.isNotEmpty)
      '$flutterRoot${Platform.pathSeparator}bin'
          '${Platform.pathSeparator}cache'
          '${Platform.pathSeparator}artifacts'
          '${Platform.pathSeparator}material_fonts'
          '${Platform.pathSeparator}MaterialIcons-Regular.otf',
    // flutter_tester: <flutter>/bin/cache/artifacts/engine/<platform>/
    '${File(Platform.resolvedExecutable).parent.parent.parent.path}'
        '${Platform.pathSeparator}material_fonts'
        '${Platform.pathSeparator}MaterialIcons-Regular.otf',
  ];
  for (final String path in candidates) {
    final File file = File(path);
    if (file.existsSync()) return file;
  }
  throw StateError('找不到 MaterialIcons 字体，候选：$candidates');
}

/// 加载产物内嵌的 NotoSansSC 与测试渲染所需的 MaterialIcons。
///
/// 字体加载必须发生在 `tester.runAsync` 内：`FontLoader.load` 依赖真实事件循环，
/// 在 fakeAsync 中直接 await 会永久挂起。
Future<void> loadAuditFont() async {
  if (_fontLoaded) return;
  final File noto = File(
    '${Directory.current.path}${Platform.pathSeparator}assets'
    '${Platform.pathSeparator}fonts'
    '${Platform.pathSeparator}NotoSansSC-VF.ttf',
  );
  if (!noto.existsSync()) {
    throw StateError('找不到内嵌字体：${noto.path}');
  }
  for (final (String family, File file) in <(String, File)>[
    (AppTheme.fontFamily, noto),
    ('MaterialIcons', _materialIconsFont()),
  ]) {
    final Uint8List bytes = file.readAsBytesSync();
    final FontLoader loader = FontLoader(family);
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
  _fontLoaded = true;
}

/// 已通过管理端准入的会话替身（测试专用）。
class AuditSessionPort implements AdminSessionPort, AdminLogoutPort {
  @override
  Future<bool> logout() async {
    await clearAdminSession();
    return true;
  }

  AuditSessionPort({
    AdminPosition position = AdminPosition.administrator,
    String displayName = '安管·管理员甲',
  }) : _snapshot = ValueNotifier<AdminSessionSnapshot>(
         AdminSessionSnapshot(
           status: AdminAdmissionStatus.admitted,
           principal: AdminPrincipal(
             userId: 'u-admin-1',
             displayName: displayName,
             position: position,
           ),
         ),
       );

  final ValueNotifier<AdminSessionSnapshot> _snapshot;

  @override
  ValueListenable<AdminSessionSnapshot> get snapshot => _snapshot;

  @override
  Future<AdminSessionSnapshot> refreshAdmission() async => _snapshot.value;

  @override
  Future<void> reportAdmissionDenied(AdminDenialReason reason) async {
    _snapshot.value = AdminSessionSnapshot.deniedBy(
      reason,
      principal: _snapshot.value.principal,
    );
  }

  @override
  Future<void> clearAdminSession() async {
    _snapshot.value = AdminSessionSnapshot.signedOut;
  }
}

/// 真实页面 + 真实管理端外壳。页面只注入测试仓库。
class AuditHarness extends StatefulWidget {
  const AuditHarness({
    super.key,
    required this.location,
    required this.page,
    required this.session,
  });

  final String location;
  final Widget page;
  final AdminSessionPort session;

  @override
  State<AuditHarness> createState() => _AuditHarnessState();
}

class _AuditHarnessState extends State<AuditHarness> {
  late final AdminAccessGuard _guard = AdminAccessGuard(widget.session);

  @override
  void dispose() {
    _guard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminSessionScope(
      session: widget.session,
      guard: _guard,
      child: AdminShell(location: widget.location, child: widget.page),
    );
  }
}

/// 以真实外壳渲染一页并等待首屏读取完成。
Future<void> pumpAuditPage(
  WidgetTester tester, {
  required Size viewport,
  required Widget page,
  required String location,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  bool adminDensity = false,
  bool standalone = false,
}) async {
  await tester.runAsync(loadAuditFont);
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final mode = VisualBrightnessController(
    brightness == Brightness.light
        ? VisualBrightness.light
        : VisualBrightness.dark,
  );
  addTearDown(mode.dispose);
  final Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.light
        ? AppTheme.of(Brightness.light, palette: AppColors.adminLight)
        : AppTheme.dark(admin: true),
    builder: (BuildContext context, Widget? child) {
      final MediaQueryData media = MediaQuery.of(context);
      // builder 包住 Navigator/Overlay：截图因此包含对话框等浮层，
      // 而不是只截到后方的业务页面。
      return RepaintBoundary(
        key: auditBoundaryKey,
        child: MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: adminDensity
              ? PaperDensityScope(
                  density: const PaperDensity(),
                  child: child ?? const SizedBox.shrink(),
                )
              : child ?? const SizedBox.shrink(),
        ),
      );
    },
    home: standalone
        ? page
        : VisualBrightnessScope(
            controller: mode,
            child: AuditHarness(
              location: location,
              page: page,
              session: AuditSessionPort(),
            ),
          ),
  );
  await tester.pumpWidget(app);
  // 首屏读取都是有限异步。给假动画一个明确上限，避免某个常驻进度动画
  // 把测试拖满 pumpAndSettle 的默认十分钟。
  await tester.pumpAndSettle(
    const Duration(milliseconds: 50),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 15),
  );
}

const Key auditBoundaryKey = Key('ui-audit-repaint-boundary');

/// 保存当前根 RepaintBoundary 的 PNG。
///
/// `toImage` / `toByteData` / 文件写入全部放进 [WidgetTester.runAsync]：
/// 这些是引擎与 IO 的真实异步任务，在 fakeAsync 区域里等待会挂起。
Future<String> captureAuditPng(
  WidgetTester tester,
  String name, {
  Directory? directory,
}) async {
  final Directory output = directory ?? auditOutputDirectory();
  final String? path = await tester.runAsync(() async {
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(auditBoundaryKey));
    final ui.Image image = await boundary.toImage(pixelRatio: 1);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name.png');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('截图任务未完成：$name');
  }
  return path;
}

/// 收集一帧内发生过的布局异常（溢出、负约束等），并清空异常队列。
List<String> drainLayoutExceptions(WidgetTester tester) {
  final List<String> messages = <String>[];
  Object? error = tester.takeException();
  while (error != null) {
    messages.add(error.toString());
    error = tester.takeException();
  }
  return messages;
}

/// 记录一个可复核的布局测量值，统一格式便于在测试输出与报告里对照。
void auditMeasure(String key, Rect rect) {
  debugPrint(
    'AUDIT_MEASURE $key '
    'left=${rect.left.toStringAsFixed(1)} '
    'top=${rect.top.toStringAsFixed(1)} '
    'width=${rect.width.toStringAsFixed(1)} '
    'height=${rect.height.toStringAsFixed(1)} '
    'right=${rect.right.toStringAsFixed(1)} '
    'bottom=${rect.bottom.toStringAsFixed(1)}',
  );
}

void auditNote(String message) => debugPrint('AUDIT_NOTE $message');

// ---------------------------------------------------------------------------
// 组织页夹具：长中文节点名 + 真实负责人/成员关系
// ---------------------------------------------------------------------------

const OrgPerson auditDeptHead = OrgPerson(
  id: 'u-head-long',
  name: '诸葛云帆·华东区域运营负责人',
  position: OrgPosition.departmentHead,
  departmentId: 'd-long',
);
const OrgPerson auditTeamLead = OrgPerson(
  id: 'u-lead-long',
  name: '欧阳星河·智能供应链平台团队长',
  position: OrgPosition.teamLeader,
  departmentId: 'd-long',
);
const OrgPerson auditMember1 = OrgPerson(
  id: 'u-m-long-1',
  name: '司马青衫·资深数据产品经理',
  position: OrgPosition.employee,
  departmentId: 'd-long',
);
const OrgPerson auditMember2 = OrgPerson(
  id: 'u-m-long-2',
  name: '上官明月·跨境物流算法工程师',
  position: OrgPosition.employee,
  departmentId: 'd-long',
);

const OrgTeam auditTeamLong = OrgTeam(
  id: 't-long',
  name: '智能供应链与跨境履约平台研发团队',
  departmentId: 'd-long',
  leader: auditTeamLead,
  members: <OrgPerson>[auditMember1, auditMember2],
);
const OrgTeam auditTeamSecond = OrgTeam(
  id: 't-long-2',
  name: '仓储自动化与机器人集成团队',
  departmentId: 'd-long',
  leader: auditMember1,
  members: <OrgPerson>[auditMember2],
);
const OrgDepartment auditDepartmentLong = OrgDepartment(
  id: 'd-long',
  name: '全球智能物流与供应链数字化研发中心',
  leader: auditDeptHead,
  teams: <OrgTeam>[auditTeamLong, auditTeamSecond],
);
const OrgDepartment auditDepartmentOther = OrgDepartment(
  id: 'd-other',
  name: '企业服务与组织发展部',
  leader: auditMember2,
  teams: <OrgTeam>[],
);

OrganizationOverview auditOrganizationOverview() => OrganizationOverview(
  viewer: const OrganizationViewer(
    userId: 'u-admin-1',
    displayName: '安管·管理员甲',
    position: OrgPosition.admin,
  ),
  snapshot: OrganizationSnapshot(
    departments: const <OrgDepartment>[
      auditDepartmentLong,
      auditDepartmentOther,
    ],
    directory: const <OrgPerson>[
      auditDeptHead,
      auditTeamLead,
      auditMember1,
      auditMember2,
    ],
  ),
);

// ---------------------------------------------------------------------------
// 首页夹具：真实计数 + 12 周真实日志分布
// ---------------------------------------------------------------------------

FakeAdminHomeRepository auditHomeRepository() {
  final FakeAdminHomeRepository repository = FakeAdminHomeRepository(
    activeHeadcount: 128,
    departmentCount: 12,
    teamCount: 37,
    goalCount: 86,
  );
  repository.wallBuilder = (DateTime from, DateTime to) {
    final List<JournalDayCount> days = <JournalDayCount>[];
    DateTime date = DateTime.utc(from.year, from.month, from.day);
    int index = 0;
    while (!date.isAfter(DateTime.utc(to.year, to.month, to.day))) {
      final int count = switch (index % 11) {
        0 => 0,
        1 => 1,
        2 => 3,
        3 => 0,
        4 => 7,
        5 => 2,
        6 => 12,
        7 => 5,
        8 => 0,
        9 => 9,
        _ => 4,
      };
      if (count > 0) {
        days.add(JournalDayCount(businessDate: date, count: count));
      }
      date = date.add(const Duration(days: 1));
      index++;
    }
    return JournalWallRead(from: from, to: to, days: days);
  };
  return repository;
}

// ---------------------------------------------------------------------------
// 目标页夹具：十条配置 + 八条进行中目标，含长中文
// ---------------------------------------------------------------------------

FakeAdminGoalRepository auditGoalRepository() {
  final List<AdminGoal> ongoing = <AdminGoal>[
    fakeGoal(
      'g-long-1',
      text: '把跨境履约时效从平均 72 小时压缩到 48 小时以内，并完成全链路可视化',
      creatorName: '诸葛云帆·华东区域运营负责人',
      creatorId: 'u-head-long',
      lastEditedAt: DateTime(2026, 9, 1, 9, 30),
    ),
    fakeGoal(
      'g-long-2',
      text: '建立面向一线团队长的月度经营复盘机制，覆盖全部十二个区域团队',
      creatorName: '欧阳星河·智能供应链平台团队长',
      creatorId: 'u-lead-long',
      lastEditedAt: DateTime(2026, 8, 31, 18, 10),
    ),
    fakeGoal('g-3', text: '完成仓储自动化试点验收'),
    fakeGoal('g-4', text: '建立客户成功分级服务标准'),
    fakeGoal('g-5', text: '将供应商准入周期缩短到十个工作日'),
    fakeGoal('g-6', text: '完成数据资产目录一期建设'),
    fakeGoal('g-7', text: '把一线管理者培训覆盖率提升到百分之九十'),
    fakeGoal('g-8', text: '上线组织健康度季度调研'),
  ];
  return FakeAdminGoalRepository(
    ongoing: ongoing,
    configIds: const <String>[
      'g-long-1',
      'g-long-2',
      'g-3',
      'g-4',
      'g-5',
      'g-6',
    ],
    access: const AdminGoalAccess(
      role: AdminGoalRole.admin,
      canView: true,
      canEdit: true,
      viewerId: 'u-admin-1',
      viewerName: '安管·管理员甲',
    ),
  );
}

/// 站点导航栏宽度（用于测量侧栏与工作区比例）。
double auditRailWidth(WidgetTester tester) =>
    tester.getSize(find.byType(AdminNavRail)).width;

double auditWorkWidth(WidgetTester tester) =>
    tester.getSize(find.byType(AdminWorkArea)).width;
