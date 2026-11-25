import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'style_app_support.dart';

void main() {
  test('全部员工路由和临时界面均有风格验收条目', () {
    final source = File('lib/field/navigation/field_routes.dart')
        .readAsStringSync();
    final actual =
        RegExp(r"static const String (\w+)\s*=")
            .allMatches(source)
            .map((m) => m.group(1)!)
            .toSet()
          ..remove('journalPersonalTopTasks');
    expect(routeCases.keys.toSet(), actual);
    final inventory = File(
      '../openspec/changes/archive/2026-11-20-add-cheerful-field-style/page-inventory.md',
    ).readAsStringSync();
    for (final name in actual) {
      expect(inventory, contains('`$name`'));
    }
    final pages = Directory('lib/field')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('_page.dart'));
    for (final page in pages) {
      expect(inventory, contains(page.path.replaceAll('\\', '/')));
    }
    for (final extra in [
      'lib/core/people_lookup/people_lookup_page.dart',
      'lib/core/auth/login/shared_login_page.dart',
      'lib/core/ui/paper_fields.dart',
      'lib/core/ui/paper_date_field.dart',
      'lib/core/ui/paper_date_time_field.dart',
    ]) {
      expect(inventory, contains(extra));
    }
  });
}
