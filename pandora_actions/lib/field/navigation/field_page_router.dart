import 'package:flutter/material.dart';
import 'package:pandora_actions/field/features/profile/profile_section.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

import '../features/customer/customer_repository.dart';
import '../features/customer/customer_route_pages.dart';

/// 把「当前路由位置」映射到具体页面。
///
/// 拆出来是为了可测：`FieldPageRouter.resolve` 是纯函数，不需要 `GoRouter`
/// 实例就能断言每个路径命中哪个页面、未知位置不会被猜成某个页面。
class FieldPageRouter {
  const FieldPageRouter._();

  static Widget? resolveCustomer({
    required String location,
    required CustomerRepository? repository,
    required bool isFounder,
    String? sessionUserId,
  }) {
    final uri = Uri.tryParse(location);
    final path = uri?.path;
    if (path == FieldRoutes.customers) {
      return repository == null
          ? const CustomerUnavailablePage()
          : CustomerDirectoryRoute(
              repository: repository,
              isFounder: isFounder,
              sessionUserId: sessionUserId,
            );
    }
    if (path == null || !path.startsWith('${FieldRoutes.customers}/')) {
      return null;
    }
    final id = int.tryParse(_segmentAfter(path, FieldRoutes.customers) ?? '');
    if (repository == null || id == null || id <= 0) {
      return const CustomerUnavailablePage();
    }
    final liaisonId = int.tryParse(uri?.queryParameters['liaisonId'] ?? '');
    return CustomerDetailRoute(
      repository: repository,
      customerId: id,
      isFounder: isFounder,
      liaisonId: liaisonId != null && liaisonId > 0 ? liaisonId : null,
    );
  }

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
    if (location == FieldRoutes.calendarPersonalTopTasks) {
      return slots.buildPersonalTopTasks(dependencies);
    }
    if (location == FieldRoutes.legacyJournalPersonalTopTasks) {
      // 旧深链路由会重定向；直接解析也兼容旧链接，页面归属视图栏。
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

  /// 切栏时的目标位置。个人十大任务已在视图栏内，不再有第二个日志面；
  /// 每个栏都只回自己的栏根。
  static String ofBranch({required FieldBranch branch}) => of(branch);
}

/// 底部导航点击后应该到达的位置。
///
/// 单独提出来是因为它有两个调用方，且必须给出**同一个**答案：
/// 生产路由（`FieldApp` 的外壳接线）与集成测试的接线。逻辑重复一份，
/// 「某个栏被重置」这类回归就会悄悄溜过去。
class FieldNavigationTarget {
  const FieldNavigationTarget._();

  /// 从 [currentLocation] 出发，点某个底部入口应到达的位置。
  ///
  /// 个人十大任务不再是日志栏的另一面，因此每个栏都只回栏根。保留
  /// [currentLocation] 参数是为了让调用方继续显式传入当前位置，便于将来
  /// 若出现栏内非根落点时集中修改。
  static String resolve({
    required FieldBranch branch,
    required String currentLocation,
  }) => FieldBranchLocation.ofBranch(branch: branch);
}
