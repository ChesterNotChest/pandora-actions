import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_controller.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_dialogs.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

void main() {
  testWidgets('空候选显示字段说明、禁用选择且可清空已有可选负责人', (tester) async {
    Map<String, String>? submitted;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              child: const Text('打开表单'),
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => OrganizationFormDialog(
                  title: '任命负责人',
                  target: '研发团队',
                  fields: const [
                    OrgFormFieldSpec.person(
                      id: 'leader',
                      label: '负责人',
                      candidates: [],
                      initialValue: '17',
                      emptyMessage: '暂无可任命的负责人。',
                    ),
                  ],
                  submitLabel: '保存',
                  onSubmit: (values) async {
                    submitted = Map.of(values);
                    return const OrgActionResult.ok('已保存');
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开表单'));
    await tester.pumpAndSettle();
    expect(find.text('暂无可任命的负责人。'), findsOneWidget);
    expect(find.textContaining('请更换筛选'), findsNothing);
    final select = find.byWidgetPredicate(
      (widget) => widget is PaperButton && widget.label == '选择职工',
    );
    expect(tester.widget<PaperButton>(select).onPressed, isNull);
    await tester.tap(select, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsNothing);
    await tester.tap(find.byTooltip('移除已选人员'));
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNothing);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(submitted?['leader'], '');
  });
}
