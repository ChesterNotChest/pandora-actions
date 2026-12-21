@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import 'admin/goal/admin_goal_page_test.dart' as goals;
import 'admin/personnel/employee_contract_preview_browser_acceptance.dart'
    as contract_preview;
import 'core/auth/shared_login_page_test.dart' as login;
import 'core/ui/refresh_interaction_regression_test.dart' as refresh;
import 'field/journal/field_journal_page_test.dart' as journal;
import 'field/personal_top_tasks/personal_top_tasks_drag_test.dart' as ranking;

// Explicit browser suite entry, outside the native *_test.dart discovery set.
// Each original scenario remains in the regular native test suite as well.
void main() {
  group('Browser: refresh', refresh.main);
  group('Browser: login', login.main);
  group('Browser: journal', journal.main);
  group('Browser: ranking', ranking.main);
  group('Browser: goals', goals.main);
  group('Browser: 合同附件同页预览', contract_preview.main);
}
