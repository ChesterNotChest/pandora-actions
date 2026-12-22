import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/customer/customer_directory_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';

class _Entry {
  _Entry({
    required this.id,
    required this.key,
    required this.name,
    required this.order,
    this.type = CustomerType.personal,
  });

  final int id;
  String key;
  String name;
  final int order;
  CustomerType type;

  CustomerView toView() => CustomerView(id: id, name: name, type: type);
}

int _keyOrder(String key) => key == '#' ? 26 : key.codeUnitAt(0) - 65;

typedef _Responder = Future<CustomerDirectoryPage> Function(
  String keyword,
  int page,
  int callIndex,
);

typedef _TypedResponder = Future<CustomerDirectoryPage> Function(
  String? customerType,
  String keyword,
  int page,
  int callIndex,
);

class _FakeRepository implements CustomerRepository {
  _FakeRepository(this.entries);

  final List<_Entry> entries;
  final List<(String, int)> requests = <(String, int)>[];
  final List<(String?, String, int)> typeRequests = <(String?, String, int)>[];
  final List<(String, int)> legacyRequests = <(String, int)>[];
  _Responder? responder;
  _TypedResponder? typedResponder;
  Future<CustomerView> Function(CustomerInput input)? onCreate;
  Future<CustomerView> Function(int id, CustomerInput input)? onUpdate;
  CustomerView Function(int id)? onLoad;
  int _calls = 0;
  int _revision = 0;

  @override
  int get directoryRevision => _revision;

  void bumpRevision() => _revision++;

  List<_Entry> orderedEntries(String keyword, {String? customerType}) {
    final filtered = entries
        .where((entry) => entry.name.contains(keyword))
        .where(
          (entry) =>
              customerType == null ||
              entry.type.name.toUpperCase() == customerType,
        )
        .toList();
    filtered.sort((a, b) {
      final order = _keyOrder(a.key).compareTo(_keyOrder(b.key));
      if (order != 0) return order;
      return a.order.compareTo(b.order);
    });
    return filtered;
  }

  CustomerDirectoryPage buildPage(
    String keyword,
    int page, {
    int size = 20,
    String? customerType,
    List<_Entry>? ordered,
    List<CustomerDirectorySection>? sections,
    int? total,
  }) {
    final sorted =
        ordered ?? orderedEntries(keyword, customerType: customerType);
    final computedSections = <CustomerDirectorySection>[];
    var offset = 0;
    for (final entry in sorted) {
      if (computedSections.isNotEmpty &&
          computedSections.last.key == entry.key) {
        final last = computedSections.removeLast();
        computedSections.add(
          CustomerDirectorySection(
            key: last.key,
            count: last.count + 1,
            firstOffset: last.firstOffset,
          ),
        );
      } else {
        computedSections.add(
          CustomerDirectorySection(
            key: entry.key,
            count: 1,
            firstOffset: offset,
          ),
        );
      }
      offset++;
    }
    return CustomerDirectoryPage(
      sections: List.unmodifiable(sections ?? computedSections),
      result: CustomerPage(
        items: sorted
            .skip(page * size)
            .take(size)
            .map((entry) => entry.toView())
            .toList(growable: false),
        page: page,
        size: size,
        total: total ?? sorted.length,
      ),
    );
  }

  List<CustomerView> viewsFor(String keyword) =>
      orderedEntries(keyword).map((entry) => entry.toView()).toList();

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async {
    requests.add((keyword, page));
    typeRequests.add((customerType, keyword, page));
    final call = _calls++;
    final typed = typedResponder;
    if (typed != null) return typed(customerType, keyword, page, call);
    final responder = this.responder;
    if (responder != null) return responder(keyword, page, call);
    return buildPage(keyword, page, size: size, customerType: customerType);
  }

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async {
    legacyRequests.add((keyword, page));
    return CustomerPage(items: const [], page: page, size: size, total: 0);
  }

  @override
  Future<CustomerView> createCustomer(CustomerInput input) async {
    final callback = onCreate;
    if (callback != null) return callback(input);
    throw StateError('createCustomer not configured');
  }

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) async {
    final callback = onUpdate;
    if (callback != null) return callback(id, input);
    throw StateError('updateCustomer not configured');
  }

  @override
  Future<CustomerView> loadCustomer(int id) async {
    final callback = onLoad;
    if (callback != null) return callback(id);
    return entries.firstWhere((entry) => entry.id == id).toView();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<_Entry> _groupedEntries() {
  final entries = <_Entry>[];
  var order = 0;
  var id = 1;
  for (var i = 0; i < 20; i++) {
    entries.add(
      _Entry(
        id: id++,
        key: 'A',
        name: '安客户${(i + 1).toString().padLeft(2, '0')}',
        order: order++,
      ),
    );
  }
  for (var i = 0; i < 23; i++) {
    entries.add(
      _Entry(
        id: id++,
        key: 'B',
        name: '北客户${(i + 1).toString().padLeft(2, '0')}',
        order: order++,
      ),
    );
  }
  for (var i = 0; i < 15; i++) {
    entries.add(
      _Entry(
        id: id++,
        key: 'Z',
        name: '浙客户${(i + 1).toString().padLeft(2, '0')}',
        order: order++,
      ),
    );
  }
  for (var i = 0; i < 2; i++) {
    entries.add(
      _Entry(id: id++, key: '#', name: '3号店${i + 1}', order: order++),
    );
  }
  return entries;
}

class _Harness {
  _Harness(this.router, this.opened);

  final GoRouter router;
  final List<int> opened;
}

Future<_Harness> _pumpDirectory(
  WidgetTester tester,
  _FakeRepository repository, {
  bool founder = false,
  double? textScale,
  Size? surfaceSize,
  Widget Function(BuildContext context, int id, GoRouterState state)?
  detailBuilder,
}) async {
  if (surfaceSize != null) {
    await tester.binding.setSurfaceSize(surfaceSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }
  final opened = <int>[];
  final router = GoRouter(
    initialLocation: '/customers',
    routes: [
      GoRoute(
        path: '/customers',
        builder: (_, _) =>
            CustomerDirectoryRoute(repository: repository, isFounder: founder),
      ),
      GoRoute(
        path: '/customers/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          opened.add(id);
          if (detailBuilder != null) {
            return detailBuilder(context, id, state);
          }
          return Scaffold(body: Center(child: Text('客户详情 $id')));
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  Widget app = MaterialApp.router(routerConfig: router);
  if (textScale != null) {
    app = MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: app,
    );
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  return _Harness(router, opened);
}

Finder get _list => find.byType(ListView);

Future<void> _selectType(WidgetTester tester, String label) async {
  await tester.tap(find.byType(DropdownButton<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('直达远端分组并双向跨页', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    expect(repository.requests, [('', 0)]);
    expect(find.text('安客户01'), findsOneWidget);
    expect(repository.legacyRequests, isEmpty);

    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(repository.requests, [('', 0), ('', 2)]);
    expect(find.byKey(const ValueKey('directory-section-Z')), findsOneWidget);
    expect(find.text('浙客户01'), findsOneWidget);
    final zHeader = tester.getTopLeft(
      find.byKey(const ValueKey('directory-section-Z')),
    );
    expect(zHeader.dy, lessThan(180));

    final ids = <int>[];
    for (final entry in repository.orderedEntries('')) {
      ids.add(entry.id);
    }
    expect(ids.toSet().length, ids.length);

    await tester.drag(_list, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(
      repository.requests.any((request) => request.$2 == 1),
      isTrue,
      reason: '向上回看前组时才按需加载第 1 页',
    );
    expect(find.textContaining('北客户'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('directory-index-#')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-section-#')), findsOneWidget);
    expect(find.text('3号店1'), findsOneWidget);
    expect(find.text('3号店2'), findsOneWidget);
    expect(
      repository.requests.where((request) => request.$2 == 2).length,
      lessThanOrEqualTo(1),
      reason: '已加载的页不重复请求',
    );
    expect(find.text('客户详情 1'), findsNothing);
  });

  testWidgets('滑动预览松手定位与空组保护', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    final harness = await _pumpDirectory(tester, repository);
    expect(repository.requests, [('', 0)]);

    final centerM = tester.getCenter(
      find.byKey(const ValueKey('directory-index-M')),
    );
    final centerA = tester.getCenter(
      find.byKey(const ValueKey('directory-index-A')),
    );
    final gesture = await tester.startGesture(centerA);
    await gesture.moveTo(centerM);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('directory-index-preview')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('directory-index-preview')),
        matching: find.text('M'),
      ),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-index-preview')), findsNothing);
    expect(repository.requests, [('', 0)], reason: 'M 是空组，松手不跳转也不请求');
    expect(harness.opened, isEmpty);

    // Drag to an enabled group and release: locate once.
    final centerZ = tester.getCenter(
      find.byKey(const ValueKey('directory-index-Z')),
    );
    final gestureZ = await tester.startGesture(centerA);
    await gestureZ.moveTo(centerZ);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('directory-index-preview')),
        matching: find.text('Z'),
      ),
      findsOneWidget,
    );
    await gestureZ.up();
    await tester.pumpAndSettle();
    expect(repository.requests, [('', 0), ('', 2)]);
    expect(harness.opened, isEmpty);

    final controllerOffsetBefore = tester
        .widget<ListView>(_list)
        .controller!
        .offset;
    final requestsBefore = repository.requests.length;
    final topIdFinder = find.text('浙客户01');
    expect(topIdFinder, findsOneWidget);
    final cancelTarget = tester.getCenter(
      find.byKey(const ValueKey('directory-index-M')),
    );
    final cancelGesture = await tester.startGesture(centerA);
    await cancelGesture.moveTo(cancelTarget);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('directory-index-preview')),
      findsOneWidget,
    );
    await cancelGesture.cancel();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-index-preview')), findsNothing);
    expect(
      tester.widget<ListView>(_list).controller!.offset,
      controllerOffsetBefore,
    );
    expect(repository.requests.length, requestsBefore);
    expect(find.text('浙客户01'), findsOneWidget);
    expect(harness.opened, isEmpty);
  });

  testWidgets('短屏和语义导航可达末组', (tester) async {
    final handle = tester.ensureSemantics();
    final repository = _FakeRepository(_groupedEntries());
    final harness = await _pumpDirectory(
      tester,
      repository,
      surfaceSize: const Size(320, 480),
      textScale: 1.8,
    );
    expect(find.byTooltip('字母索引'), findsOneWidget);
    await tester.tap(find.byTooltip('字母索引'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-panel-#')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('directory-panel-#')));
    await tester.pumpAndSettle();
    expect(find.text('3号店1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('3号店1'));
    await tester.pumpAndSettle();
    expect(harness.opened, [59]);
    handle.dispose();
  });

  testWidgets('短屏语义入口与常规屏字母语义', (tester) async {
    final handle = tester.ensureSemantics();
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    await tester.pumpAndSettle();
    final semanticsZ = tester.getSemantics(find.bySemanticsLabel('Z'));
    expect(semanticsZ.label, contains('Z'));
    expect(semanticsZ.flagsCollection.isButton, isTrue);
    expect(semanticsZ.flagsCollection.isEnabled, Tristate.isTrue);
    final semanticsM = tester.getSemantics(find.bySemanticsLabel('M'));
    expect(semanticsM.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('关键词与索引联动并丢弃迟到响应', (tester) async {
    final entries = [
      ..._groupedEntries(),
      _Entry(id: 100, key: 'Z', name: '浙江商贸', order: 200),
      _Entry(id: 101, key: 'A', name: '安徽商贸', order: 201),
    ];
    final repository = _FakeRepository(entries);
    await _pumpDirectory(tester, repository);
    final searchGate = Completer<void>();
    repository.responder = (keyword, page, call) async {
      if (keyword == '商贸' && page == 0 && call == 1) {
        await searchGate.future;
      }
      return repository.buildPage(keyword, page);
    };
    // Start a slow search, then clear before it returns.
    await tester.enterText(find.byType(TextField), '商贸');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('安客户01'), findsOneWidget);
    searchGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('安客户01'), findsOneWidget);
    expect(find.text('浙江商贸'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '',
    );

    // Search restricts groups to matching results and keeps the keyword.
    await tester.enterText(find.byType(TextField), '商贸');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('浙江商贸'), findsOneWidget);
    expect(find.text('安徽商贸'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('浙江商贸'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '商贸',
    );
    // No matches: empty state and no navigation letters.
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('无匹配客户'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    // Clearing restores all visible customers and returns to the first group.
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    expect(find.text('安客户01'), findsOneWidget);
    expect(repository.requests.last, ('', 0));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '',
    );
  });

  testWidgets('跨组失败重试与失权清理', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    var failZ = true;
    repository.responder = (keyword, page, call) async {
      if (page == 2 && failZ) {
        failZ = false;
        throw StateError('timeout');
      }
      return repository.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('安客户01'), findsOneWidget);
    expect(find.text('客户读取失败，重试'), findsOneWidget);
    expect(repository.requests, [('', 0), ('', 2)]);
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    expect(find.text('浙客户01'), findsOneWidget);
    expect(repository.requests, [('', 0), ('', 2), ('', 2)]);

    // Access denied clears existing entries immediately and ignores late data.
    final delayedPage = Completer<CustomerDirectoryPage>();
    final fresh = _FakeRepository(_groupedEntries());
    await tester.pumpWidget(const SizedBox());
    await _pumpDirectory(tester, fresh);
    fresh.responder = (keyword, page, call) async {
      if (page == 1) return delayedPage.future;
      if (page == 2) throw AppFailure.forbidden();
      return fresh.buildPage(keyword, page);
    };
    // Scroll to trigger page 1 background loading while it remains pending.
    tester.widget<ListView>(_list).controller!.jumpTo(1500);
    await tester.pump();
    expect(fresh.requests.any((request) => request.$2 == 1), isTrue);
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('安客户01'), findsNothing);
    expect(find.text('A'), findsNothing);
    delayedPage.complete(fresh.buildPage('', 1));
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('北客户21'), findsNothing);
    expect(fresh.legacyRequests, isEmpty);
  });

  testWidgets('重复ID丢弃冲突页且仅恢复一次', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    var conflictOnce = true;
    repository.responder = (keyword, page, call) async {
      if (page == 2 && conflictOnce) {
        conflictOnce = false;
        final normal = repository.buildPage(keyword, page);
        final duplicated = [
          ...normal.result.items.take(2),
          const CustomerView(
            id: 1,
            name: '冲突重复客户',
            type: CustomerType.personal,
          ),
          ...normal.result.items.skip(2),
        ].take(20).toList();
        return CustomerDirectoryPage(
          sections: normal.sections,
          result: CustomerPage(
            items: duplicated,
            page: page,
            size: 20,
            total: normal.result.total,
          ),
        );
      }
      return repository.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('冲突重复客户'), findsNothing);
    expect(find.text('浙客户01'), findsOneWidget);
    expect(repository.requests, [('', 0), ('', 2), ('', 0), ('', 2)]);

    // Conflict during recovery stops automatic requests and asks for refresh.
    await tester.pumpWidget(const SizedBox());
    final second = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, second);
    second.responder = (keyword, page, call) async {
      if (page == 0 && call == 2) {
        final normal = second.buildPage(keyword, page);
        return CustomerDirectoryPage(
          sections: normal.sections,
          result: CustomerPage(
            items: [...normal.result.items.take(1), normal.result.items.first],
            page: page,
            size: 20,
            total: normal.result.total,
          ),
        );
      }
      if (page == 2) {
        final normal = second.buildPage(keyword, page);
        return CustomerDirectoryPage(
          sections: normal.sections,
          result: CustomerPage(
            items: [
              const CustomerView(
                id: 1,
                name: '冲突重复客户',
                type: CustomerType.personal,
              ),
              ...normal.result.items.take(19),
            ],
            page: page,
            size: 20,
            total: normal.result.total,
          ),
        );
      }
      return second.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('冲突重复客户'), findsNothing);
    expect(find.text('安客户01'), findsNothing);
    expect(find.textContaining('手动刷新'), findsOneWidget);
    expect(second.requests, [('', 0), ('', 2), ('', 0)]);
    final stoppedRequests = second.requests.length;
    await tester.pump(const Duration(milliseconds: 100));
    expect(second.requests.length, stoppedRequests);
  });

  testWidgets('分组位置变动重定位及目标消失', (tester) async {
    final entries = _groupedEntries();
    final repository = _FakeRepository(entries);
    await _pumpDirectory(tester, repository);
    var shiftOnce = true;
    repository.responder = (keyword, page, call) async {
      if (page == 2 && shiftOnce) {
        shiftOnce = false;
        // Move 4 B customers to '#'; Z keeps 15 rows but now starts at 39.
        for (final entry
            in repository.entries.where((entry) => entry.key == 'B').take(4)) {
          entry.key = '#';
        }
        return repository.buildPage(keyword, page);
      }
      return repository.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(repository.requests, [('', 0), ('', 2), ('', 0), ('', 1), ('', 2)]);
    expect(find.text('浙客户01'), findsOneWidget);
    expect(find.byKey(const ValueKey('directory-section-Z')), findsOneWidget);

    // Target disappears: recovery falls back to the first non-empty group.
    await tester.pumpWidget(const SizedBox());
    final fresh = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, fresh);
    fresh.responder = (keyword, page, call) async {
      if (page == 2) {
        for (final entry in fresh.entries.where((entry) => entry.key == 'Z')) {
          entry.key = '#';
        }
        return fresh.buildPage(keyword, page);
      }
      return fresh.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('安客户01'), findsOneWidget);
    expect(find.text('浙客户01'), findsNothing);
  });

  testWidgets('详情返回和改名刷新', (tester) async {
    final entries = [
      _Entry(id: 1, key: 'A', name: '安客户', order: 0),
      _Entry(id: 2, key: 'Z', name: '浙客户', order: 1),
    ];
    final repository = _FakeRepository(entries);
    late BuildContext detailContext;
    var detailId = 0;
    final harness = await _pumpDirectory(
      tester,
      repository,
      detailBuilder: (context, id, state) {
        detailContext = context;
        detailId = id;
        return Scaffold(
          body: Column(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('系统返回'),
              ),
              TextButton(
                onPressed: () {
                  repository.bumpRevision();
                  Navigator.of(context).pop();
                },
                child: const Text('保存返回'),
              ),
              TextButton(
                onPressed: () {
                  repository.bumpRevision();
                  repository.bumpRevision();
                  Navigator.of(context).pop();
                },
                child: const Text('多次保存返回'),
              ),
              const Text('详情页'),
            ],
          ),
        );
      },
    );
    // Search then open detail and return without changes.
    await tester.enterText(find.byType(TextField), '客户');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final requestsAfterSearch = repository.requests.length;
    await tester.tap(find.text('浙客户'));
    await tester.pumpAndSettle();
    expect(find.text('详情页'), findsOneWidget);
    expect(detailId, 2);
    expect(detailContext.mounted, isTrue);
    await tester.tap(find.text('系统返回'));
    await tester.pumpAndSettle();
    expect(repository.requests.length, requestsAfterSearch);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '客户',
    );

    // Rename moves the customer to a new group; multiple saves merge to one refresh.
    await tester.tap(find.text('浙客户'));
    await tester.pumpAndSettle();
    repository.entries[1]
      ..key = 'M'
      ..name = '商贸客户';
    await tester.tap(find.text('多次保存返回'));
    await tester.pumpAndSettle();
    expect(repository.requests.length, requestsAfterSearch + 1);
    expect(find.byKey(const ValueKey('directory-section-M')), findsOneWidget);
    expect(find.text('商贸客户'), findsOneWidget);
    expect(find.textContaining('浙客户'), findsNothing);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '客户',
    );
    expect(harness.opened, [2, 2]);
  });

  testWidgets('新建匹配客户后启用原空组', (tester) async {
    final entries = [
      _Entry(id: 1, key: 'A', name: '安客户', order: 0),
      _Entry(id: 2, key: 'B', name: '北客户', order: 1),
    ];
    final repository = _FakeRepository(entries);
    await _pumpDirectory(tester, repository, founder: true);
    final before = repository.requests.length;
    // Cancel dialog: no refresh.
    await tester.tap(find.byTooltip('新建客户'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repository.requests.length, before);

    repository.onCreate = (input) async {
      final created = _Entry(id: 3, key: 'Z', name: input.name, order: 99);
      repository.entries.add(created);
      return created.toView();
    };
    await tester.tap(find.byTooltip('新建客户'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(Form),
            matching: find.byType(EditableText),
          )
          .first,
      '浙江新客户',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repository.requests.length, before + 1);
    expect(find.byKey(const ValueKey('directory-section-Z')), findsOneWidget);
    expect(find.text('浙江新客户'), findsOneWidget);
    // The newly enabled Z index is tappable.
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    expect(find.text('浙江新客户'), findsOneWidget);
  });

  testWidgets('可见页失败后等待显式重试不再自动请求', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    var failPage1 = true;
    repository.responder = (keyword, page, call) async {
      if (page == 1 && failPage1) throw StateError('timeout');
      return repository.buildPage(keyword, page);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    tester.widget<ListView>(_list).controller!.jumpTo(1800);
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump();
    }
    expect(repository.requests.where((request) => request.$2 == 1).length, 1);
    expect(find.text('客户读取失败，重试'), findsOneWidget);

    // The error stays until the user retries; unrelated rebuilds do not retry.
    await tester.pump();
    await tester.pump();
    expect(find.text('客户读取失败，重试'), findsOneWidget);
    expect(repository.requests.where((request) => request.$2 == 1).length, 1);

    failPage1 = false;
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    expect(find.text('客户读取失败，重试'), findsNothing);
    expect(repository.requests.where((request) => request.$2 == 1).length, 2);
  });

  testWidgets('清空搜索回首组而不复用旧定位', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    await tester.enterText(find.byType(TextField), '客户');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pumpAndSettle();
    final beforeClear = tester.widget<ListView>(_list).controller!.offset;
    expect(beforeClear, greaterThan(1000));
    expect(find.byKey(const ValueKey('directory-section-Z')), findsOneWidget);

    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pumpAndSettle();
    final afterClear = tester.widget<ListView>(_list).controller!.offset;
    expect(afterClear, lessThan(200));
    expect(find.byKey(const ValueKey('directory-section-A')), findsOneWidget);
    expect(find.text('安客户01'), findsOneWidget);
    expect(repository.requests.last, ('', 0));
    expect(repository.requests.where((request) => request.$2 == 2).length, 1);
  });

  testWidgets('旧定位结果不能覆盖更新的组选择', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    await _pumpDirectory(tester, repository);
    final zGate = Completer<CustomerDirectoryPage>();
    repository.responder = (keyword, page, call) async {
      if (page == 2 && call == 1) return zGate.future;
      return repository.buildPage(keyword, page);
    };

    await tester.tap(find.byKey(const ValueKey('directory-index-Z')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('directory-index-B')));
    await tester.pumpAndSettle();
    expect(find.text('北客户01'), findsOneWidget);
    final offsetB = tester.widget<ListView>(_list).controller!.offset;

    zGate.complete(repository.buildPage('', 2));
    await tester.pumpAndSettle();
    expect(find.text('北客户01'), findsOneWidget);
    expect(find.text('浙客户01'), findsNothing);
    expect(
      tester.widget<ListView>(_list).controller!.offset,
      closeTo(offsetB, 1),
    );
  });

  testWidgets('首屏失败只显示一个重试入口', (tester) async {
    final repository = _FakeRepository(_groupedEntries());
    var failFirst = true;
    repository.responder = (keyword, page, call) async {
      if (page == 0 && failFirst) {
        failFirst = false;
        throw StateError('timeout');
      }
      return repository.buildPage(keyword, page);
    };
    await _pumpDirectory(tester, repository);
    expect(find.text('客户读取失败，重试'), findsOneWidget);
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    expect(find.text('客户读取失败，重试'), findsNothing);
    expect(find.text('安客户01'), findsOneWidget);
  });

  testWidgets('顶部筛选与默认全部', (tester) async {
    final repository = _FakeRepository([
      _Entry(id: 1, key: 'A', name: '安个人', order: 0),
      _Entry(
        id: 2,
        key: 'B',
        name: '北企业',
        order: 1,
        type: CustomerType.enterprise,
      ),
    ]);
    await _pumpDirectory(tester, repository, founder: true);
    expect(repository.typeRequests, [(null, '', 0)]);
    expect(find.text('全部'), findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsNothing);
    expect(find.byTooltip('新建客户'), findsOneWidget);
    expect(find.text('导入'), findsNothing);
    expect(find.byTooltip('导入客户 Excel'), findsNothing);

    await _selectType(tester, '个人');
    expect(repository.typeRequests.last, ('PERSONAL', '', 0));
    expect(find.text('安个人'), findsOneWidget);
    expect(find.text('北企业'), findsNothing);

    await _selectType(tester, '企业');
    expect(repository.typeRequests.last, ('ENTERPRISE', '', 0));
    expect(find.text('北企业'), findsOneWidget);
    expect(find.text('安个人'), findsNothing);

    await _selectType(tester, '全部');
    expect(repository.typeRequests.last, (null, '', 0));
    expect(find.text('安个人'), findsOneWidget);
    expect(find.text('北企业'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final admin = _FakeRepository([
      _Entry(id: 1, key: 'A', name: '安个人', order: 0),
    ]);
    await _pumpDirectory(tester, admin, founder: false);
    expect(admin.typeRequests, [(null, '', 0)]);
    expect(find.byTooltip('新建客户'), findsNothing);
    expect(find.text('导入'), findsNothing);
  });

  testWidgets('类型关键词分组分页同源', (tester) async {
    final entries = <_Entry>[];
    var id = 1;
    for (var i = 0; i < 22; i++) {
      entries.add(
        _Entry(
          id: id++,
          key: 'A',
          name: '安商贸${i.toString().padLeft(2, '0')}',
          order: i,
        ),
      );
    }
    for (var i = 0; i < 3; i++) {
      entries.add(_Entry(id: id++, key: 'B', name: '北商贸$i', order: 100 + i));
    }
    for (var i = 0; i < 2; i++) {
      entries.add(
        _Entry(
          id: id++,
          key: 'Z',
          name: '浙商贸$i',
          order: 200 + i,
          type: CustomerType.enterprise,
        ),
      );
    }
    final repository = _FakeRepository(entries);
    await _pumpDirectory(tester, repository);
    expect(repository.typeRequests, [(null, '', 0)]);

    await _selectType(tester, '个人');
    expect(repository.typeRequests.last, ('PERSONAL', '', 0));
    expect(find.text('安商贸00'), findsOneWidget);
    expect(find.text('浙商贸0'), findsNothing);
    final personalPage = repository.buildPage('', 0, customerType: 'PERSONAL');
    expect(personalPage.result.total, 25);
    expect(
      personalPage.sections.map((s) => '${s.key}:${s.count}:${s.firstOffset}'),
      ['A:22:0', 'B:3:22'],
    );
    expect(
      personalPage.sections.fold<int>(0, (sum, s) => sum + s.count),
      personalPage.result.total,
    );

    await tester.enterText(find.byType(TextField), '商贸');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.typeRequests.last, ('PERSONAL', '商贸', 0));
    await tester.tap(find.byKey(const ValueKey('directory-index-B')));
    await tester.pumpAndSettle();
    expect(repository.typeRequests.last, ('PERSONAL', '商贸', 1));
    expect(find.text('北商贸0'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '商贸',
    );

    await _selectType(tester, '企业');
    expect(repository.typeRequests.last, ('ENTERPRISE', '商贸', 0));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '商贸',
    );
    expect(find.text('浙商贸0'), findsOneWidget);
    expect(find.text('安商贸00'), findsNothing);

    await tester.enterText(find.byType(TextField), '安商贸');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.typeRequests.last, ('ENTERPRISE', '安商贸', 0));
    expect(find.text('无匹配客户'), findsOneWidget);
    expect(find.byKey(const ValueKey('directory-index-A')), findsNothing);

    await _selectType(tester, '个人');
    expect(repository.typeRequests.last, ('PERSONAL', '安商贸', 0));
    expect(find.text('安商贸00'), findsOneWidget);
    expect(find.text('北商贸0'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    final lateRepository = _FakeRepository([
      _Entry(id: 1, key: 'A', name: '旧个人', order: 0),
      _Entry(
        id: 2,
        key: 'B',
        name: '新企业',
        order: 1,
        type: CustomerType.enterprise,
      ),
    ]);
    await _pumpDirectory(tester, lateRepository);
    final gate = Completer<CustomerDirectoryPage>();
    lateRepository.typedResponder = (type, keyword, page, call) async {
      if (type == 'PERSONAL') return gate.future;
      return lateRepository.buildPage(keyword, page, customerType: type);
    };
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('个人').last);
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pump();
    await tester.tap(find.text('企业').last);
    await tester.pumpAndSettle();
    expect(lateRepository.typeRequests.last, ('ENTERPRISE', '', 0));
    expect(find.text('新企业'), findsOneWidget);
    gate.complete(lateRepository.buildPage('', 0, customerType: 'PERSONAL'));
    await tester.pumpAndSettle();
    expect(find.text('新企业'), findsOneWidget);
    expect(find.text('旧个人'), findsNothing);
  });

  testWidgets('筛选权限失败隔离', (tester) async {
    final entries = <_Entry>[];
    var id = 1;
    for (var i = 0; i < 22; i++) {
      entries.add(
        _Entry(
          id: id++,
          key: 'A',
          name: '安企业${i.toString().padLeft(2, '0')}',
          order: i,
          type: CustomerType.enterprise,
        ),
      );
    }
    for (var i = 0; i < 3; i++) {
      entries.add(
        _Entry(
          id: id++,
          key: 'B',
          name: '北企业$i',
          order: 100 + i,
          type: CustomerType.enterprise,
        ),
      );
    }
    entries.add(
      _Entry(
        id: id++,
        key: 'A',
        name: '安个人',
        order: 200,
        type: CustomerType.personal,
      ),
    );
    final repository = _FakeRepository(entries);
    await _pumpDirectory(tester, repository);
    await _selectType(tester, '企业');
    expect(repository.typeRequests.last, ('ENTERPRISE', '', 0));

    await tester.enterText(find.byType(TextField), '企业');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.typeRequests.last, ('ENTERPRISE', '企业', 0));

    var failB = true;
    repository.typedResponder = (type, keyword, page, call) async {
      if (type == 'ENTERPRISE' && keyword == '企业' && page == 1 && failB) {
        failB = false;
        throw StateError('timeout');
      }
      return repository.buildPage(keyword, page, customerType: type);
    };
    await tester.tap(find.byKey(const ValueKey('directory-index-B')));
    await tester.pumpAndSettle();
    expect(find.text('客户读取失败，重试'), findsOneWidget);
    expect(find.text('安企业01'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '企业',
    );
    expect(
      tester
          .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
          .value,
      'ENTERPRISE',
    );
    await tester.tap(find.text('客户读取失败，重试'));
    await tester.pumpAndSettle();
    expect(repository.typeRequests.last, ('ENTERPRISE', '企业', 1));
    expect(find.text('北企业0'), findsOneWidget);

    final delayed = Completer<CustomerDirectoryPage>();
    repository.typedResponder = (type, keyword, page, call) async {
      if (type == 'ENTERPRISE' && keyword == '' && page == 0) {
        return delayed.future;
      }
      if (type == 'PERSONAL') throw AppFailure.forbidden();
      return repository.buildPage(keyword, page, customerType: type);
    };
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pump();
    await tester.tap(find.text('个人').last);
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('安企业01'), findsNothing);
    expect(find.text('A'), findsNothing);
    delayed.complete(repository.buildPage('', 0, customerType: 'ENTERPRISE'));
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('安企业01'), findsNothing);
    expect(
      tester
          .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
          .value,
      '',
    );
  });

  test('重试成功后仍提示其他失败页', () async {
    final repository = _FakeRepository(_groupedEntries());
    final controller = CustomerDirectoryController(repository);
    addTearDown(controller.dispose);
    await controller.loadInitial();
    var failPage1 = true;
    var failPage2 = true;
    repository.responder = (keyword, page, call) async {
      if (page == 1 && failPage1) throw StateError('page-1');
      if (page == 2 && failPage2) throw StateError('page-2');
      return repository.buildPage(keyword, page);
    };
    await controller.jumpToGroup('B');
    await controller.jumpToGroup('Z');
    expect(controller.errorPage, 2);
    expect(controller.failedPages, containsAll(<int>[1, 2]));

    failPage2 = false;
    await controller.retry();
    expect(controller.failedPages, {1});
    expect(controller.errorPage, 1);
    expect(controller.error, isNotNull);
  });

  test('首屏重试后恢复原定位', () async {
    final repository = _FakeRepository(_groupedEntries());
    final controller = CustomerDirectoryController(repository);
    addTearDown(controller.dispose);
    await controller.loadInitial();
    await controller.jumpToGroup('Z');
    expect(controller.currentGroupKey, 'Z');

    var failFirst = true;
    repository.responder = (keyword, page, call) async {
      if (page == 0 && failFirst) {
        failFirst = false;
        throw StateError('timeout');
      }
      return repository.buildPage(keyword, page);
    };
    await controller.refreshAfterChange();
    expect(controller.hasSnapshot, isFalse);
    expect(controller.errorPage, 0);

    await controller.retry();
    expect(controller.hasSnapshot, isTrue);
    expect(controller.currentGroupKey, 'Z');
    expect(controller.pendingScrollOffset, 43);
  });
}
