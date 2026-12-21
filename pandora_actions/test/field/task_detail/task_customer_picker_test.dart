import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_list_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/features/customer/widgets/task_customer_picker.dart';

import 'fakes.dart';

void main() {
  testWidgets('候选第二页失败保留并切条件丢弃旧响应', (tester) async {
    final candidates = List<CustomerView>.generate(
      21,
      (index) => CustomerView(
        id: index + 1,
        name: '候选 ${index + 1}',
        type: CustomerType.personal,
      ),
    );
    final repository = FakeCustomerCandidates(customers: candidates)
      ..failNextPage = true;
    final controller = CustomerPagedController<CustomerView>(
      (keyword, page, size) => repository.listTaskCreateCandidates(
        keyword: keyword,
        page: page,
        size: size,
      ),
      isAccessDenied: isCustomerAccessDenied,
    );
    addTearDown(controller.dispose);
    List<CustomerView>? picked;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await showTaskCustomerPicker(
                  context,
                  candidates: controller,
                  multiSelect: true,
                );
              },
              child: const Text('打开客户选择'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开客户选择'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('候选 1'));
    await tester.pumpAndSettle();

    final more = find.text('加载更多（共 21 位客户）');
    await tester.scrollUntilVisible(
      more,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(controller.items, hasLength(20));
    await tester.scrollUntilVisible(
      find.text('候选 20'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('候选 20'), findsOneWidget);
    expect(find.text('候选 21'), findsNothing);
    expect(find.text('重试'), findsOneWidget);

    final gate = Completer<void>();
    repository
      ..failNextPage = false
      ..pageGate = gate;
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(controller.busy, isTrue);

    final search = find.byType(TextField);
    await tester.enterText(search, '新查询');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('暂无可选客户'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('候选 21'), findsNothing);

    final keyword128 = List.filled(128, '客').join();
    await tester.enterText(search, keyword128);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requestedKeywords.last, keyword128);
    final requested = repository.requestedKeywords.length;

    await tester.enterText(search, '$keyword128客');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requestedKeywords, hasLength(requested));
    expect(find.text('最多输入 128 个字符'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      '$keyword128客',
    );

    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(picked?.map((item) => item.id), <int>[1]);
  });
}
