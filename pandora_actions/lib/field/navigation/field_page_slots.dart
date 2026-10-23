import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_subordinate_page.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/pages/field_ai_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

/// 路由交给页面的依赖包。
///
/// 保持与首次发布一致的形状：页面槽位接收它，页面也可以改用
/// `FieldPageDependencies.of(context)` 读取同一份（推荐后者，永远是当前值）。
typedef FieldPageContext = FieldPageDependencies;

/// 顶层页面构造。
typedef FieldPageBuilder = Widget Function(FieldPageContext context);

/// 带路径参数的页面构造（任务详情、日志只读全文）。
typedef FieldPageBuilderWithId = Widget Function(
  FieldPageContext context,
  String id,
);

/// 员工端路由表的**页面接线点**。
///
/// 每个槽位的默认实现都是该页的**真实页面类**（已全部交付），因此默认槽位
/// 就已经是完整可用的生产接线；注入槽位只用于让路由渲染测试替身。
///
/// 各页数据端口由页面自己解析（页内 scope / 未连接即显式失败），
/// 因此这里不传递 repository：路由层不持有业务数据边界，也不猜端点。
///
/// 与各页面 owner 已对齐的构造签名（`repository` 类参数都是可选的）：
///
/// ```dart
/// const FieldHomePage({Key? key, FieldHomeRepository? repository, FieldHomeClock? clock});
/// const FieldCalendarPage({Key? key, FieldCalendarRepository? repository});
/// const FieldJournalPage({Key? key, JournalRepository? repository, JournalNavigator? navigator, JournalClock? clock});
/// const JournalHistoryPage({Key? key, JournalRepository? repository, JournalNavigator? navigator});
/// const JournalSubordinatePage({Key? key, JournalRepository? repository, JournalNavigator? navigator});
/// const JournalDetailPage({Key? key, required String id, JournalRepository? repository});
/// const FieldPersonalTopTasksPage({Key? key, PersonalTopTasksRepository? repository, ValueChanged<String>? openTaskDetail});
/// const FieldAiPage({Key? key, AiAnalysisRepository? repository, DateTime Function()? clock});
/// const FieldProfilePage({Key? key, ProfileRepository? repository, ProfileSessionPort? session, ProfileSection section});
/// const FieldTaskDetailPage({Key? key, required String taskId, TaskDetailRepository? repository});
/// ```
@immutable
class FieldPageSlots {
  const FieldPageSlots({
    this.home,
    this.calendar,
    this.journal,
    this.personalTopTasks,
    this.journalHistory,
    this.journalSubordinates,
    this.journalHistoryDetail,
    this.ai,
    this.profile,
    this.profileSection,
    this.taskDetail,
  });

  /// 主页。
  final FieldPageBuilder? home;

  /// 视图页（月/周/日）。
  final FieldPageBuilder? calendar;

  /// 日志页（当天编辑）。
  final FieldPageBuilder? journal;

  /// 日志入口的另一面：个人十大任务（含页内选择列表）。
  final FieldPageBuilder? personalTopTasks;

  /// 日志历史列表子视图。
  final FieldPageBuilder? journalHistory;

  /// 下级日志列表子视图（上级查看下级，不含本人）。
  final FieldPageBuilder? journalSubordinates;

  /// 日志只读全文；历史列表与首页摘要共用。
  final FieldPageBuilderWithId? journalHistoryDetail;

  /// AI 分析页。
  final FieldPageBuilder? ai;

  /// 我的页（概览）。
  final FieldPageBuilder? profile;

  /// 我的页的页内分区（修改个人信息 / 修改密码）；与 [profile] 是同一页面。
  final Widget Function(FieldPageContext context, ProfileSection section)?
  profileSection;

  /// 任务完整详情。
  final FieldPageBuilderWithId? taskDetail;

  /// 是否所有页面槽位都已接真实实现（默认即满足；注入替身也不改变结论）。
  bool get isFullyWired => true;

  Widget buildHome(FieldPageContext context) =>
      home?.call(context) ??
      FieldHomePage(
        repository: context.homeRepository,
        businessTime: context.businessTime,
      );

  Widget buildCalendar(FieldPageContext context) =>
      calendar?.call(context) ??
      FieldCalendarPage(
        repository: context.calendarRepository,
        businessTime: context.businessTime,
      );

  Widget buildJournal(FieldPageContext context) =>
      journal?.call(context) ??
      FieldJournalPage(
        repository: context.journalRepository,
        businessTime: context.businessTime,
      );

  Widget buildPersonalTopTasks(FieldPageContext context) =>
      personalTopTasks?.call(context) ??
      FieldPersonalTopTasksPage(repository: context.personalTopTasksRepository);

  Widget buildJournalHistory(FieldPageContext context) =>
      journalHistory?.call(context) ??
      JournalHistoryPage(repository: context.journalRepository);

  Widget buildJournalSubordinates(FieldPageContext context) =>
      journalSubordinates?.call(context) ??
      JournalSubordinatePage(repository: context.journalRepository);

  Widget buildJournalHistoryDetail(FieldPageContext context, String id) =>
      journalHistoryDetail?.call(context, id) ??
      JournalDetailPage(
        id: id,
        repository: context.journalRepository,
        businessTime: context.businessTime,
      );

  Widget buildAi(FieldPageContext context) =>
      ai?.call(context) ??
      FieldAiPage(
        repository: context.aiRepository,
        businessTime: context.businessTime,
      );

  Widget buildProfile(FieldPageContext context) =>
      profile?.call(context) ??
      FieldProfilePage(
        repository: context.profileRepository,
        session: context.profileSession,
        businessTime: context.businessTime,
      );

  Widget buildProfileSection(
    FieldPageContext context,
    ProfileSection section,
  ) =>
      profileSection?.call(context, section) ??
      FieldProfilePage(
        repository: context.profileRepository,
        session: context.profileSession,
        businessTime: context.businessTime,
        section: section,
      );

  Widget buildTaskDetail(FieldPageContext context, String id) =>
      taskDetail?.call(context, id) ??
      FieldTaskDetailPage(
        taskId: id,
        repository: context.taskDetailRepository,
        assigneeDirectory: context.assigneeDirectory,
      );
}

/// 页面尚未接入时的呈现。
///
/// 默认槽位已全部接真实页面，因此生产路径上不会出现本组件；它保留给
/// **测试替身缺省**与将来新增路由的过渡期，明确写出缺少什么、由谁提供、
/// 该文件在哪，并且**不提供任何业务动作**（没有假表单、没有假数据、没有假成功），
/// 以免把未完成当成完成验收。
class FieldPageUnavailable extends StatelessWidget {
  const FieldPageUnavailable({
    super.key,
    required this.page,
    required this.className,
    required this.file,
    required this.owner,
    this.detail,
  });

  /// 页面名称（人类可读）。
  final String page;

  /// 缺失的类名。
  final String className;

  /// 应提供该页面的文件路径。
  final String file;

  /// 负责该页面的 capability。
  final String owner;

  /// 路径参数等补充信息。
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              PaperIcon(
                PaperGlyph.warning,
                size: 56,
                color: colors.ink,
                semanticLabel: '页面尚未接入',
              ),
              const SizedBox(height: AppSpace.md),
              Text(
                '$page 尚未接入',
                style: text.section.copyWith(color: colors.ink),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                '该页面由 $owner 提供，路由已就绪。',
                style: text.body.copyWith(color: colors.inkMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.md),
              SelectableText(
                detail == null
                    ? '$file\nclass $className'
                    : '$file\nclass $className\n$detail',
                style: text.dense.copyWith(color: colors.inkMuted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
