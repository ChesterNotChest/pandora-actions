import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview_stub.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

void main() {
  Future<void> pumpFrames(WidgetTester tester, {int frames = 12}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              hostContext = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    return hostContext;
  }

  Future<void> closePreview(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
  }

  testWidgets('本地字节与延迟加载共用同一预览入口', (tester) async {
    final host = await pumpHost(tester);
    final bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 1, 2];
    showEmployeeContractAttachmentPreview(host, 'a.pdf', bytes: bytes);
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    await closePreview(tester);

    showEmployeeContractAttachmentPreview(
      host,
      'b.pdf',
      loadBytes: () async => bytes,
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('字节实际传入PDF显示组件', (tester) async {
    final host = await pumpHost(tester);
    final bytes = List<int>.generate(9, (i) => i + 1);
    showEmployeeContractAttachmentPreview(host, 'sized.pdf', bytes: bytes);
    await pumpFrames(tester);
    final view = tester.widget<EmployeeContractPdfView>(
      find.byType(EmployeeContractPdfView),
    );
    expect(view.bytes, same(bytes));
    expect(find.byKey(const Key('employee-contract-pdf-stub')), findsOneWidget);
  });

  testWidgets('本地字节直接显示且不调用附件读取', (tester) async {
    final host = await pumpHost(tester);
    final bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d];
    showEmployeeContractAttachmentPreview(host, 'local.pdf', bytes: bytes);
    await tester.pump();
    expect(
      find.byKey(const Key('employee-contract-preview-loading')),
      findsNothing,
    );
    expect(
      tester
          .widget<EmployeeContractPdfView>(find.byType(EmployeeContractPdfView))
          .bytes,
      same(bytes),
    );
    await closePreview(tester);
  });

  testWidgets('加载失败窗内提示且可关闭', (tester) async {
    final host = await pumpHost(tester);
    showEmployeeContractAttachmentPreview(
      host,
      'bad.pdf',
      loadBytes: () async => throw AppFailure.forbidden(message: '无权读取该附件。'),
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-error')),
      findsOneWidget,
    );
    expect(find.text('无权读取该附件。'), findsOneWidget);
    expect(find.byType(EmployeeContractPdfView), findsNothing);
    await closePreview(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
  });

  testWidgets('关闭预览后迟到加载被丢弃且不创建PDF视图', (tester) async {
    final host = await pumpHost(tester);
    final gate = Completer<List<int>>();
    showEmployeeContractAttachmentPreview(
      host,
      'late.pdf',
      loadBytes: () => gate.future,
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-loading')),
      findsOneWidget,
    );
    await closePreview(tester);
    gate.complete(<int>[0x25, 0x50, 0x44, 0x46, 0x2d]);
    await pumpFrames(tester);
    expect(find.byType(EmployeeContractPdfView), findsNothing);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('closeSignal通知且isCurrent为假时关闭当前预览并丢弃迟到加载', (tester) async {
    final host = await pumpHost(tester);
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final gate = Completer<List<int>>();
    showEmployeeContractAttachmentPreview(
      host,
      'switch.pdf',
      loadBytes: () => gate.future,
      closeSignal: notifier,
      isCurrent: () => notifier.value == 0,
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    notifier.value = 1;
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    gate.complete(<int>[0x25, 0x50, 0x44, 0x46, 0x2d]);
    await pumpFrames(tester);
    expect(find.byType(EmployeeContractPdfView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closeSignal通知但isCurrent为真时保持预览', (tester) async {
    final host = await pumpHost(tester);
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d];
    showEmployeeContractAttachmentPreview(
      host,
      'keep.pdf',
      bytes: bytes,
      closeSignal: notifier,
      isCurrent: () => notifier.value == 0,
    );
    await pumpFrames(tester);
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    notifier.value = 0;
    notifier.notifyListeners();
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
  });

  testWidgets('共享预览入口不要求userId且两类来源复用同一组件', (tester) async {
    final host = await pumpHost(tester);
    final local = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 7];
    // 本地草稿：无 userId/contractId 概念，直接传字节。
    showEmployeeContractAttachmentPreview(host, 'draft.pdf', bytes: local);
    await pumpFrames(tester);
    final draftView = tester.widget<EmployeeContractPdfView>(
      find.byType(EmployeeContractPdfView),
    );
    expect(draftView.bytes, same(local));
    await closePreview(tester);
    // 已保存合同：经 loadBytes 受控读取，复用同一弹窗与 PDF 视图组件。
    showEmployeeContractAttachmentPreview(
      host,
      'saved.pdf',
      loadBytes: () async => local,
    );
    await pumpFrames(tester);
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('预览上方有其它弹窗时关闭只移除预览路由', (tester) async {
    final host = await pumpHost(tester);
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final routeRef = ValueNotifier<Route<void>?>(null);
    showEmployeeContractAttachmentPreview(
      host,
      'under.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d],
      closeSignal: notifier,
      isCurrent: () => notifier.value == 0,
      routeRef: routeRef,
    );
    await pumpFrames(tester);
    final previewRoute = routeRef.value;
    expect(previewRoute, isNotNull);

    // 在预览之上再压一个独立确认弹窗。
    showDialog<void>(
      context: host,
      builder: (_) => const AlertDialog(
        key: Key('upper-confirm-dialog'),
        title: Text('上层确认'),
      ),
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('upper-confirm-dialog')), findsOneWidget);

    // 控制器变化使 isCurrent 为假：只移除预览路由，上层弹窗必须保留。
    notifier.value = 1;
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(find.byKey(const Key('upper-confirm-dialog')), findsOneWidget);
    expect(previewRoute!.isActive, isFalse);
    expect(routeRef.value, isNull);
  });

  testWidgets('routeRef 指向本预览路由且关闭后清空', (tester) async {
    final host = await pumpHost(tester);
    final routeRef = ValueNotifier<Route<void>?>(null);
    addTearDown(routeRef.dispose);
    showEmployeeContractAttachmentPreview(
      host,
      'ref.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d],
      routeRef: routeRef,
    );
    await pumpFrames(tester);
    final route = routeRef.value;
    expect(route, isNotNull);
    expect(route!.isActive, isTrue);
    await closePreview(tester);
    expect(route.isActive, isFalse);
    expect(routeRef.value, isNull);
  });
}
