import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../../navigation/field_page_dependencies.dart';
import '../../navigation/session_bound_route.dart';
import 'field_person_calendar_page.dart';

/// 从人员查找回调打开目标员工视图。
///
/// 目标页压在当前根 Navigator 上，因此下面的 `PeopleLookupPage` 保留原层级、
/// 关键词与滚动位置；返回时先回到人员查找。它不改变底部五入口。
Future<void> openPersonCalendarOverlay(
  BuildContext context, {
  required String personId,
  LookupPerson? person,
  FieldPageDependencies? dependencies,
  VoidCallback? onBack,
}) async {
  final FieldPageDependencies resolved =
      dependencies ?? FieldPageDependencies.of(context);
  final session = resolved.sessionController;
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (routeContext) {
        final page = FieldPersonCalendarPage(
          personId: personId,
          person: person,
          sessionController: session,
          onBack: onBack ?? () => Navigator.of(routeContext).maybePop(),
        );
        final Widget content = session == null
            ? page
            : SessionGate(controller: session, child: page);
        return FieldPageDependenciesScope(
          dependencies: resolved,
          child: session == null
              ? content
              : SessionBoundRoute(controller: session, child: content),
        );
      },
    ),
  );
}
