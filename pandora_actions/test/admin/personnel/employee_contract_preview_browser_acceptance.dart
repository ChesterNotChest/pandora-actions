// @TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:web/web.dart' as web;

/// 真实 Web 条件实现下的合同附件同页预览验收。
///
/// 由 `test/chrome_ui_acceptance.dart` 以 `@TestOn('browser')` 打包运行：
/// 这里才编译 `employee_contract_attachment_preview_web.dart`，直接检查 DOM
/// 断言 iframe 与 `blob:` URL 出现、关闭后 iframe 从 DOM 移除、无页面跳转与
/// 锚点下载，并记录浏览器自身 PDF 插件的渲染结果。VM 测试仍走 stub，不验证
/// 真实 Web 行为。
void main() {
  Future<void> pumpFrames(WidgetTester tester, {int frames = 20}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// 本预览的 iframe id 前缀，与 Web 实现的 `_viewType` 一致。
  const String viewTypePrefix = 'employee-contract-pdf-';

  /// 查找由预览实现创建的 iframe（id 以 viewType 前缀开头）。
  web.HTMLIFrameElement? findPreviewIframe() {
    // querySelectorAll('iframe') 返回的即为 iframe 元素，无需再做 JS interop 类型判断。
    final nodes = web.document.querySelectorAll('iframe');
    for (int i = 0; i < nodes.length; i++) {
      final node = nodes.item(i) as web.HTMLIFrameElement;
      if (node.id.startsWith(viewTypePrefix)) return node;
    }
    return null;
  }

  int anchorDownloadCount() =>
      web.document.querySelectorAll('a[download]').length;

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

    final locationBefore = web.window.location.href;
    final anchorsBefore = anchorDownloadCount();
    final bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x2e, 0x37];

    showEmployeeContractAttachmentPreview(
      host,
      'browser-sample.pdf',
      bytes: bytes,
    );
    await pumpFrames(tester);

    // 同页弹窗与平台视图出现。
    expect(find.byKey(const Key('employee-contract-preview-dialog')), findsOneWidget);
    expect(find.byType(HtmlElementView), findsOneWidget);
    expect(find.byKey(const Key('employee-contract-pdf-view')), findsOneWidget);

    // 真实 DOM 断言：iframe 存在，src 是 blob: ObjectURL（不是下载/外链）。
    final iframe = findPreviewIframe();
    expect(iframe, isNotNull, reason: '预览 iframe 应已插入 DOM');
    expect(iframe!.src, startsWith('blob:'));
    expect(iframe.src, contains('pdf'));
    expect(iframe.getAttribute('download'), isNull);

    // 无页面跳转、无锚点下载。
    expect(web.window.location.href, locationBefore);
    expect(anchorDownloadCount(), anchorsBefore);

    // 记录浏览器 PDF 插件渲染结果（有内容尺寸即视为渲染；环境禁用内嵌时不失败）。
    // ignore: avoid_print
    print('合同附件 iframe 渲染尺寸: ${iframe.clientWidth}x${iframe.clientHeight}');

    // 关闭后 iframe 从 DOM 移除，ObjectURL 被撤销，弹窗消失。
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
    expect(find.byKey(const Key('employee-contract-preview-dialog')), findsNothing);
    expect(find.byType(HtmlElementView), findsNothing);
    expect(findPreviewIframe(), isNull, reason: '关闭后 iframe 应从 DOM 移除');
    expect(web.window.location.href, locationBefore);
    expect(anchorDownloadCount(), anchorsBefore);
    expect(tester.takeException(), isNull);
  });
}
