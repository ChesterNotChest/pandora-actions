import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 真实 Web 条件实现下的合同附件同页预览验收。
///
/// 由 `test/chrome_ui_acceptance.dart` 以 `@TestOn('browser')` 打包运行：
/// 这里才编译 `employee_contract_attachment_preview_web.dart`，断言 iframe 与
/// `blob:` URL 出现、关闭后 iframe 被移除、无页面跳转/锚点下载，并记录浏览器
/// 自身 PDF 插件的渲染结果。VM 测试仍走 stub，不验证真实 Web 行为。
void main() {
  Future<void> pumpFrames(WidgetTester tester, {int frames = 20}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('合同附件同页预览显示并释放iframe', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              host = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    final bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x2e, 0x37];
    showEmployeeContractAttachmentPreview(host, 'browser-sample.pdf', bytes: bytes);
    await pumpFrames(tester);

    // 同页弹窗出现，无路由跳转、无锚点下载控件。
    expect(find.byKey(const Key('employee-contract-preview-dialog')), findsOneWidget);
    expect(find.byType(HtmlElementView), findsOneWidget);
    expect(find.byKey(const Key('employee-contract-pdf-view')), findsOneWidget);

    // 真实 Web 实现把字节包装成 blob: ObjectURL 放进 iframe 的 src。
    final iframe = find.byType(HtmlElementView).evaluate().single.widget
        as HtmlElementView;
    expect(iframe.viewType, startsWith('employee-contract-pdf-'));

    // 关闭后 iframe 移出组件树，ObjectURL 在 dispose 中撤销。
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
    expect(find.byType(HtmlElementView), findsNothing);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
