import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/customer/customer_directory_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_directory_page.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

final _boundary = GlobalKey();

class _Entry {
  const _Entry(this.id, this.key, this.name, this.order, {this.phone});

  final int id;
  final String key;
  final String name;
  final int order;
  final String? phone;

  CustomerView toView() => CustomerView(
    id: id,
    name: name,
    type: CustomerType.enterprise,
    contact: phone == null
        ? null
        : CustomerProjection((contactName: '联系人', contactPhone: phone)),
  );
}

int _keyOrder(String key) => key == '#' ? 26 : key.codeUnitAt(0) - 65;

List<_Entry> _entries() {
  final raw = <(String, String, String?)>[
    ('A', '阿明工作室', null),
    ('A', '安德科技', '13800000001'),
    ('A', '安陆商贸', '13800000002'),
    ('A', '爱普生电子', null),
    ('A', '安泰物流', '13800000003'),
    ('A', '安欣诊所', null),
    ('A', '奥创软件', '13800000004'),
    ('B', '北辰科技', '13800000005'),
    ('B', '北京星河', null),
    ('B', '博远咨询', '13800000006'),
    ('B', '百川科技', null),
    ('B', '宝丰农业', '13800000007'),
    ('B', '倍思设计', null),
    ('B', '比邻教育', '13800000008'),
    ('B', '冰城食品', null),
    ('M', '明远科技', '13800000009'),
    ('M', '麦田文化', null),
    ('M', '美联医疗', '13800000010'),
    ('M', '蒙牛乳业', null),
    ('M', '梦想科技', '13800000011'),
    ('M', '沐阳环保', null),
    ('Z', '中兴科技', '13800000012'),
    ('Z', '张三', null),
    ('Z', '浙江联合', '13800000013'),
    ('Z', '庄河商贸', null),
    ('Z', '智汇未来', '13800000014'),
    ('Z', '紫金保险', null),
    ('Z', '中远海运', '13800000015'),
    ('Z', '卓悦酒店', null),
    ('#', '3号店', '13800000016'),
    ('#', '2026客户', null),
    ('#', '@符号客户', '13800000017'),
  ];
  return [
    for (var i = 0; i < raw.length; i++)
      _Entry(i + 1, raw[i].$1, raw[i].$2, i, phone: raw[i].$3),
  ];
}

class _PreviewRepository implements CustomerRepository {
  final entries = _entries();

  List<_Entry> _sorted(String keyword) {
    final matches =
        entries.where((entry) => entry.name.contains(keyword)).toList()
          ..sort((a, b) {
            final group = _keyOrder(a.key).compareTo(_keyOrder(b.key));
            return group != 0 ? group : a.order.compareTo(b.order);
          });
    return matches;
  }

  CustomerDirectoryPage _page(String keyword, int page, int size) {
    final sorted = _sorted(keyword);
    final sections = <CustomerDirectorySection>[];
    for (var offset = 0; offset < sorted.length; offset++) {
      final key = sorted[offset].key;
      if (sections.isEmpty || sections.last.key != key) {
        sections.add(
          CustomerDirectorySection(key: key, count: 1, firstOffset: offset),
        );
      } else {
        final last = sections.removeLast();
        sections.add(
          CustomerDirectorySection(
            key: last.key,
            count: last.count + 1,
            firstOffset: last.firstOffset,
          ),
        );
      }
    }
    return CustomerDirectoryPage(
      sections: List.unmodifiable(sections),
      result: CustomerPage(
        items: sorted
            .skip(page * size)
            .take(size)
            .map((entry) => entry.toView())
            .toList(growable: false),
        page: page,
        size: size,
        total: sorted.length,
      ),
    );
  }

  @override
  int get directoryRevision => 0;

  @override
  Future<CustomerDirectoryPage> listCustomerDirectory({
    required String keyword,
    required int page,
    required int size,
    String? customerType,
  }) async => _page(keyword, page, size);

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpDirectory(
  WidgetTester tester,
  _PreviewRepository repository, {
  required Size size,
  double scale = 1,
  FieldVisualStyle style = FieldVisualStyle.cheerful,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    final loader = FontLoader(AppTheme.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  final controller = CustomerDirectoryController(repository);
  addTearDown(controller.dispose);
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: navigator,
        theme: style.theme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            padding: const EdgeInsets.only(top: 24, bottom: 16),
            viewPadding: const EdgeInsets.only(top: 24, bottom: 16),
          ),
          child: child!,
        ),
        home: const SizedBox.shrink(),
      ),
    ),
  );
  await tester.pump();
  navigator.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => FieldCustomerDirectoryPage(
        controller: controller,
        onOpenCustomer: (_) {},
        onCreateCustomer: () {},
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 100));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('../outputs/style-review/customer-directory/$name.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  testWidgets('常规屏', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
    );
    expect(tester.takeException(), isNull);
    await _capture(tester, '01-regular');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('常规屏经典主题', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
      style: FieldVisualStyle.classic,
    );
    expect(tester.takeException(), isNull);
    await _capture(tester, '09-classic-regular');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('短屏大字', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(320, 480),
      scale: 1.8,
    );
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('字母索引'), findsOneWidget);
    await _capture(tester, '02-short-large-text');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('常规字号紧凑字母面板', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 400),
    );
    await tester.tap(find.byTooltip('字母索引'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, '08-compact-index-panel');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('短屏字母面板', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(320, 480),
      scale: 1.8,
    );
    await tester.tap(find.byTooltip('字母索引'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, '03-short-index-panel');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('拖动预览', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
    );
    final start = tester.getCenter(
      find.byKey(const ValueKey('directory-index-A')),
    );
    final target = tester.getCenter(
      find.byKey(const ValueKey('directory-index-M')),
    );
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(target);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('directory-index-preview')),
      findsOneWidget,
    );
    await _capture(tester, '04-drag-preview');
    await gesture.up();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('搜索联动', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
    );
    await tester.enterText(find.byType(TextField), '科技');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _capture(tester, '05-search-filtered');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('搜索空态', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
    );
    await tester.enterText(find.byType(TextField), '不存在');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('无匹配客户'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, '06-search-empty');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('末组', (tester) async {
    await _pumpDirectory(
      tester,
      _PreviewRepository(),
      size: const Size(390, 844),
    );
    await tester.tap(find.byKey(const ValueKey('directory-index-#')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('directory-section-#')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, '07-last-group');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
