// @TestOn('browser')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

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
  Future<void> pumpFrames(WidgetTester tester, {int frames = 8}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        // Widget pump 使用模拟时钟，平台视图还需真正的引擎帧进入 DOM。
        final dispatcher = ui.PlatformDispatcher.instance;
        final previousDrawFrame = dispatcher.onDrawFrame;
        final rendered = Completer<void>();
        dispatcher.onDrawFrame = () {
          try {
            for (final view in tester.binding.renderViews) {
              view.compositeFrame();
            }
          } finally {
            dispatcher.onDrawFrame = previousDrawFrame;
            rendered.complete();
          }
        };
        dispatcher.scheduleFrame();
        await rendered.future;
        final frame = Completer<void>();
        web.window.requestAnimationFrame(
          ((JSNumber _) => frame.complete()).toJS,
        );
        await frame.future;
      });
    }
  }

  int anchorDownloadCount() =>
      web.document.querySelectorAll('a[download]').length;

  testWidgets('合同附件同页预览显示并释放iframe', (tester) async {
    final environment = ui_web.TestEnvironment.instance;
    ui_web.TestEnvironment.setUp(
      ui_web.TestEnvironment(
        ignorePlatformMessages: false,
        forceTestFonts: environment.forceTestFonts,
        disableFontFallbacks: environment.disableFontFallbacks,
        keepSemanticsDisabledOnUpdate:
            environment.keepSemanticsDisabledOnUpdate,
        defaultToTestUrlStrategy: environment.defaultToTestUrlStrategy,
      ),
    );
    addTearDown(() => ui_web.TestEnvironment.setUp(environment));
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
    final bytes = base64Decode(
      'JVBERi0xLjQKMSAwIG9iago8PCAvVHlwZSAvQ2F0YWxvZyAvUGFnZXMgMiAwIFIgPj4KZW5kb2Jq'
      'CjIgMCBvYmoKPDwgL1R5cGUgL1BhZ2VzIC9LaWRzIFszIDAgUl0gL0NvdW50IDEgPj4KZW5kb2Jq'
      'CjMgMCBvYmoKPDwgL1R5cGUgL1BhZ2UgL1BhcmVudCAyIDAgUiAvTWVkaWFCb3ggWzAgMCAzMDAg'
      'MjAwXSAvUmVzb3VyY2VzIDw8IC9Gb250IDw8IC9GMSA0IDAgUiA+PiA+PiAvQ29udGVudHMgNSAw'
      'IFIgPj4KZW5kb2JqCjQgMCBvYmoKPDwgL1R5cGUgL0ZvbnQgL1N1YnR5cGUgL1R5cGUxIC9CYXNl'
      'Rm9udCAvSGVsdmV0aWNhID4+CmVuZG9iago1IDAgb2JqCjw8IC9MZW5ndGggNDggPj4Kc3RyZWFt'
      'CkJUIC9GMSAxOCBUZiAyMCAxNTAgVGQgKENvbnRyYWN0IHByZXZpZXcpIFRqIEVUCmVuZHN0cmVhbQpl'
      'bmRvYmoKeHJlZgowIDYKMDAwMDAwMDAwMCA2NTUzNSBmIAowMDAwMDAwMDA5IDAwMDAwIG4gCjAw'
      'MDAwMDAwNTggMDAwMDAgbiAKMDAwMDAwMDExNSAwMDAwMCBuIAowMDAwMDAwMjQxIDAwMDAwIG4g'
      'CjAwMDAwMDAzMTEgMDAwMDAgbiAKdHJhaWxlcgo8PCAvU2l6ZSA2IC9Sb290IDEgMCBSID4+CnN0'
      'YXJ0eHJlZgo0MDgKJSVFT0YK',
    );

    showEmployeeContractAttachmentPreview(
      host,
      'browser-sample.pdf',
      bytes: bytes,
    );
    await pumpFrames(tester);

    // 同页弹窗与平台视图出现。
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(HtmlElementView), findsOneWidget);
    expect(find.byKey(const Key('employee-contract-pdf-view')), findsOneWidget);

    // 真实 DOM 断言：iframe 存在，src 是 blob: ObjectURL（不是下载/外链）。
    final surface = tester.widget<PlatformViewSurface>(
      find.byType(PlatformViewSurface),
    );
    final iframe = ui_web.platformViewRegistry.getViewById(
      surface.controller.viewId,
    ) as web.HTMLIFrameElement;
    expect(iframe.isConnected, isTrue, reason: '预览 iframe 应已插入 DOM');
    expect(iframe.src, startsWith('blob:'));
    final previewUrl = iframe.src;
    await tester.runAsync(() async {
      final response = await web.window.fetch(previewUrl.toJS).toDart;
      expect(response.headers.get('content-type'), 'application/pdf');
      final body = await response.arrayBuffer().toDart;
      expect(body.toDart.asUint8List(), bytes);
    });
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
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(find.byType(HtmlElementView), findsNothing);
    expect(iframe.isConnected, isFalse, reason: '关闭后 iframe 应从 DOM 移除');
    await tester.runAsync(() async {
      await expectLater(
        web.window.fetch(previewUrl.toJS).toDart,
        throwsA(anything),
      );
    });
    expect(web.window.location.href, locationBefore);
    expect(anchorDownloadCount(), anchorsBefore);
    expect(tester.takeException(), isNull);
  });
}
