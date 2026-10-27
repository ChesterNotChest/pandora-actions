import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';

void main() {
  test('targetViewIsRootOverlayNotSixthTab', () {
    expect(FieldRoutes.personCalendarPath('77'), '/people/77/calendar');
    expect(FieldRoutes.personCalendar, '/people/:personId/calendar');
    expect(FieldRoutes.topLevel, hasLength(5));
    expect(FieldTabRegistry.descriptors, hasLength(5));
    expect(FieldRoutes.topLevel, isNot(contains(FieldRoutes.personCalendar)));
    expect(
      FieldRoutes.topLevel.where((String path) => path.contains('/people/')),
      isEmpty,
    );
    // 目标路由不属于任何底部栏；返回由根 Navigator 负责，不切栏。
    expect(FieldRoutes.branchOf('/people/77/calendar'), isNull);
    expect(FieldRoutes.branchOf('/calendar'), isNotNull);
  });
}
