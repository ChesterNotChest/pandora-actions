import 'package:flutter/material.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

/// 把「当前路由位置」映射到具体页面。
///
/// 拆出来是为了可测：`FieldPageRouter.resolve` 是纯函数，不需要 `GoRouter`
/// 实例就能断言每个路径命中哪个页面、未知位置不会被猜成某个页面。
class FieldPageRouter {
  const FieldPageRouter._();

  /// 依位置构建当前页面。
  ///
  /// 返回 `null` 表示该位置不是员工端页面（交给 `AppRouter` 的兜底页）。
  static Widget? resolve({
    required String location,
    required FieldPageSlots slots,
    required FieldPageDependencies dependencies,
  }) {
    if (location == FieldRoutes.home) return slots.buildHome(dependencies);
    if (location == FieldRoutes.calendar) {
      return slots.buildCalendar(dependencies);
    }
    if (location == FieldRoutes.journal) {
      return slots.buildJournal(dependencies);
    }
    if (location == FieldRoutes.journalPersonalTopTasks) {
      return slots.buildPersonalTopTasks(dependencies);
    }
    if (location == FieldRoutes.journalHistory) {
      return slots.buildJournalHistory(dependencies);
    }
    if (location == FieldRoutes.journalSubordinates) {
      return slots.buildJournalSubordinates(dependencies);
    }

    final String? journalDetailId = _segmentAfter(
      location,
      FieldRoutes.journalHistory,
    );
    if (journalDetailId != null) {
      return slots.buildJournalHistoryDetail(dependencies, journalDetailId);
    }

    final String? taskId = _segmentAfter(location, '/task');
    if (taskId != null) return slots.buildTaskDetail(dependencies, taskId);

    if (location == FieldRoutes.ai) return slots.buildAi(dependencies);
    if (location == FieldRoutes.profile) {
      return slots.buildProfile(dependencies);
    }

    // 「我的」的页内分区：仍是同一个页面、同一个栏，不新增顶层入口。
    final ProfileSection? section = ProfileSectionResolver.sectionOf(location);
    if (section != null) {
      return slots.buildProfileSection(dependencies, section);
    }
    return null;
  }

  /// 取出紧跟在 [prefix] 之后的那一段；越界、为空或后面还有更多段时返回 `null`。
  ///
  /// 例：`_segmentAfter('/task/42', '/task') == '42'`；
  /// `_segmentAfter('/task/42/edit', '/task') == null`（当前没有更深的任务子页，
  /// 出现时应当显式新增路由，而不是被这里吞掉）。
  static String? _segmentAfter(String location, String prefix) {
    if (!location.startsWith('$prefix/')) return null;
    final rest = location.substring(prefix.length + 1);
    if (rest.isEmpty || rest.contains('/')) return null;
    // 去掉查询串，仅用于路径参数定位。
    final queryIndex = rest.indexOf('?');
    final path = queryIndex >= 0 ? rest.substring(0, queryIndex) : rest;
    return path.isEmpty ? null : Uri.decodeComponent(path);
  }
}

/// 「我的」页内分区的位置解析。
///
/// 三个分区共用一个页面（`FieldProfilePage(section: ...)`），因此它们不是三个
/// 顶层入口，也不各自实现一套页面。位置 → 分区的映射放在这里，页面 owner 不在
/// 路由层重复判断。
class ProfileSectionResolver {
  const ProfileSectionResolver._();

  static ProfileSection? sectionOf(String location) {
    if (location == FieldRoutes.profileEdit) return ProfileSection.edit;
    if (location == FieldRoutes.profilePassword) return ProfileSection.password;
    return null;
  }
}

/// 底部导航的目标位置。每个栏只有**一个**栏根位置。
class FieldBranchLocation {
  const FieldBranchLocation._();

  static String of(FieldBranch branch) => switch (branch) {
    FieldBranch.home => FieldRoutes.home,
    FieldBranch.calendar => FieldRoutes.calendar,
    FieldBranch.journal => FieldRoutes.journal,
    FieldBranch.ai => FieldRoutes.ai,
    FieldBranch.profile => FieldRoutes.profile,
  };

  /// 切换栏时保留日志入口当前的面，避免用户翻到个人十大任务后切走再回来
  /// 又跳回日志页。
  static String ofBranch({
    required FieldBranch branch,
    required JournalFace journalFace,
  }) =>
      branch == FieldBranch.journal &&
          journalFace == JournalFace.personalTopTasks
      ? FieldRoutes.journalPersonalTopTasks
      : of(branch);
}

/// 底部导航点击后应该到达的位置。
///
/// 单独提出来是因为它有两个调用方，且必须给出**同一个**答案：
/// 生产路由（`FieldApp` 的外壳接线）与集成测试的接线。逻辑重复一份，
/// 「日志面被重置」这类回归就会悄悄溜过去。
class FieldNavigationTarget {
  const FieldNavigationTarget._();

  /// 从 [currentLocation] 出发，点某个底部入口应到达的位置。
  ///
  /// [visibleJournalFace] 是外壳**当前正在呈现**的面：详情类路由上 URL 不再
  /// 携带面信息，此时位置推不出面，必须由外壳告知；缺省时按位置判断。
  static String resolve({
    required FieldBranch branch,
    required String currentLocation,
    JournalFace? visibleJournalFace,
  }) => FieldBranchLocation.ofBranch(
    branch: branch,
    journalFace: visibleJournalFace ?? journalFaceOf(currentLocation),
  );

  /// 位置所表达的日志面。非日志位置保守地按日志页处理。
  static JournalFace journalFaceOf(String location) =>
      location == FieldRoutes.journalPersonalTopTasks
      ? JournalFace.personalTopTasks
      : JournalFace.journal;
}
