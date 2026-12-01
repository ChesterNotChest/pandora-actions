import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_list_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';

void main() {
  CustomerPage<int> result(int page, List<int> items, {int total = 21}) =>
      CustomerPage(items: items, page: page, size: 20, total: total);

  test('翻页失权后移除旧记录与可见总数', () async {
    final denied = StateError('forbidden');
    final controller = CustomerPagedController<int>((_, page, _) async {
      if (page == 0) return result(0, List.generate(20, (n) => n));
      throw denied;
    }, isAccessDenied: (failure) => identical(failure, denied));
    addTearDown(controller.dispose);
    await controller.loadNext();
    expect(controller.total, 21);
    await controller.loadNext();
    expect(controller.items, isEmpty);
    expect(controller.total, 0);
    expect(controller.hasMore, isFalse);
    expect(controller.error, same(denied));
  });

  test(
    'failed page retains existing entries and retries the same page',
    () async {
      final requested = <int>[];
      final controller = CustomerPagedController<int>((
        keyword,
        page,
        size,
      ) async {
        requested.add(page);
        if (page == 0) return result(page, List.generate(20, (n) => n));
        if (requested.length == 2) throw StateError('temporary failure');
        return result(page, [20]);
      });
      addTearDown(controller.dispose);
      await controller.loadNext();
      await controller.loadNext();
      expect(controller.items, hasLength(20));
      expect(controller.total, 21);
      expect(controller.error, isA<StateError>());
      await controller.loadNext();
      expect(requested, [0, 1, 1]);
      expect(controller.items, List.generate(21, (n) => n));
      expect(controller.hasMore, isFalse);
    },
  );

  test(
    'changed search discards an old response and rejects excess input',
    () async {
      final old = Completer<CustomerPage<int>>();
      final calls = <String>[];
      final controller = CustomerPagedController<int>((keyword, page, size) {
        calls.add(keyword);
        return keyword.isEmpty
            ? old.future
            : Future.value(result(0, [99], total: 1));
      });
      addTearDown(controller.dispose);
      final initial = controller.loadNext();
      await controller.search(' new ');
      old.complete(result(0, [1]));
      await initial;
      expect(controller.items, [99]);
      await controller.search(List.filled(129, '😀').join());
      expect(controller.keywordError, isNotNull);
      expect(calls, ['', 'new']);
      expect(controller.items, [99]);
    },
  );
}
