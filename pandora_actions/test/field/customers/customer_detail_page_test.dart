import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

class _Repository implements CustomerRepository {
  final pending = <int, Completer<CustomerView>>{};
  final updates = <CustomerInput>[];
  final updateCompleters = <Completer<CustomerView>>[];
  final pageCalls = <(String, int, int, int)>[];

  Completer<CustomerView> get update => updateCompleters.last;

  @override
  Future<CustomerPage<CustomerBenefit>> listCustomerBenefits(
    int id, {
    required int page,
    required int size,
  }) async {
    pageCalls.add(('benefits', id, page, size));
    return CustomerPage(
      items: [_benefit(21)],
      page: page,
      size: size,
      total: 21,
    );
  }

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) async => CustomerPage(items: const [], page: page, size: size, total: 0);

  @override
  Future<CustomerView> updateCustomer(int id, CustomerInput input) {
    updates.add(input);
    final completer = Completer<CustomerView>();
    updateCompleters.add(completer);
    return completer.future;
  }

  @override
  Future<CustomerView> loadCustomer(int id) =>
      pending.putIfAbsent(id, Completer<CustomerView>.new).future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerBenefit _benefit(int id) => (
  relationId: id,
  membershipId: 100 + id,
  name: '会员权益-$id',
  benefitsContent: '权益说明',
  updatedAt: DateTime.utc(2026, 1, 1, 0, 0, id),
);

const _customer = CustomerView(
  id: 1,
  name: '测试企业',
  type: CustomerType.enterprise,
  address: CustomerProjection('测试地址'),
);

void main() {
  test('切换客户后旧第二页不会追加', () async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final first = controller.open(1, isFounder: false);
    repository.pending[1]!.complete(_customer);
    await first;
    final pending = Completer<CustomerPage<CustomerBenefit>>();
    final old = controller.collection<CustomerBenefit>(
      (id, page, size) {
        expect((id, page, size), (1, 1, 20));
        return pending.future;
      },
      initialPage: CustomerPage(
        items: List.generate(20, (index) => _benefit(index + 1)),
        page: 0,
        size: 20,
        total: 21,
      ),
    );
    addTearDown(old.dispose);
    final next = old.loadNext();
    final second = controller.open(2, isFounder: false);
    repository.pending[2]!.complete(
      const CustomerView(id: 2, name: '新客户', type: CustomerType.ordinary),
    );
    await second;
    pending.complete(
      CustomerPage(items: [_benefit(21)], page: 1, size: 20, total: 21),
    );
    await next;
    expect(controller.view!.id, 2);
    expect(controller.view!.membershipBenefits, isNull);
    expect(old.items, hasLength(20));
  });

  testWidgets('三种授权投影中的仅会员/无会员两态', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    for (final id in [1, 2]) {
      final pending = controller.open(id, isFounder: false);
      repository.pending[id]!.complete(
        CustomerView(
          id: id,
          name: '客户 $id',
          type: CustomerType.ordinary,
          membershipBenefits: id == 1
              ? CustomerPage(items: [_benefit(1)], page: 0, size: 20, total: 1)
              : null,
        ),
      );
      await pending;
      await tester.pumpAndSettle();
      expect(find.text('当前会员权益'), id == 1 ? findsOneWidget : findsNothing);
      expect(find.text('会员合同'), findsNothing);
      expect(find.text('人员授权'), findsNothing);
      expect(find.byTooltip('资料编辑'), findsNothing);
      expect(find.textContaining('加载更多'), findsNothing);
      expect(find.textContaining('隐藏'), findsNothing);
      expect(find.text('暂无记录'), findsNothing);
      expect(
        find.textContaining('会员权益-1'),
        id == 1 ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('卡通客户权益正文像素不被卡片前景覆盖', (tester) async {
    for (final brightness in Brightness.values) {
      final repository = _Repository();
      final controller = CustomerDetailController(
        repository,
        isAccessDenied: (_) => false,
      );
      addTearDown(controller.dispose);
      final opening = controller.open(1, isFounder: false);
      repository.pending[1]!.complete(
        CustomerView(
          id: 1,
          name: '中国银行',
          type: CustomerType.enterprise,
          membershipBenefits: CustomerPage(
            items: [_benefit(1)],
            page: 0,
            size: 20,
            total: 1,
          ),
        ),
      );
      await opening;
      final boundaryKey = GlobalKey();
      final theme = CheerfulTheme.of(brightness);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: RepaintBoundary(
            key: boundaryKey,
            child: FieldCustomerDetailPage(
              controller: controller,
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = find.textContaining('会员权益-1');
      expect(text, findsOneWidget);
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final textRect = tester
          .getRect(text)
          .shift(-boundary.localToGlobal(Offset.zero))
          .deflate(2);
      final capture = (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return (image, pixels);
      }))!;
      final (image, pixels) = capture;
      final ink = theme.extension<AppColors>()!.ink;
      int inkPixels = 0;
      for (int y = textRect.top.ceil(); y < textRect.bottom.floor(); y++) {
        for (int x = textRect.left.ceil(); x < textRect.right.floor(); x++) {
          final offset = (y * image.width + x) * 4;
          final distance =
              (pixels.getUint8(offset) - (ink.r * 255).round()).abs() +
              (pixels.getUint8(offset + 1) - (ink.g * 255).round()).abs() +
              (pixels.getUint8(offset + 2) - (ink.b * 255).round()).abs();
          if (distance < 45) inkPixels++;
        }
      }
      image.dispose();
      expect(
        inkPixels,
        greaterThan(50),
        reason: '$brightness 的权益文字必须实际可见，不能只存在于控件树',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('只读当前会员加载第21条', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final open = controller.open(1, isFounder: false);
    repository.pending[1]!.complete(
      CustomerView(
        id: 1,
        name: '测试客户',
        type: CustomerType.ordinary,
        membershipBenefits: CustomerPage(
          items: List.generate(20, (index) => _benefit(index + 1)),
          page: 0,
          size: 20,
          total: 21,
        ),
      ),
    );
    await open;
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.pageCalls, isEmpty);
    final more = find.text('加载更多（共 21 条）').hitTestable();
    await tester.scrollUntilVisible(more, 200);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(repository.pageCalls, [('benefits', 1, 1, 20)]);
    expect(find.textContaining('会员权益-21'), findsOneWidget);
    expect(more, findsNothing);
  });

  test('失权后清空资料和编辑草稿', () async {
    final repository = _Repository();
    final denied = StateError('forbidden');
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (failure) => identical(failure, denied),
    );
    addTearDown(controller.dispose);
    final open = controller.open(1, isFounder: true);
    repository.pending[1]!.complete(_customer);
    await open;
    controller.beginEdit();
    final save = controller.save(controller.draft!);
    repository.update.completeError(denied);

    expect(await save, isFalse);
    expect(controller.accessLost, isTrue);
    expect(controller.canManage, isFalse);
    expect(controller.view, isNull);
    expect(controller.draft, isNull);
    expect(controller.saving, isFalse);
  });

  testWidgets('founder edits in place and cancelling restores read mode', (
    tester,
  ) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    unawaited(controller.open(1, isFounder: true));
    repository.pending[1]!.complete(_customer);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('测试企业'), findsOneWidget);
    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    expect(find.byType(Form), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(Form), findsNothing);
    expect(find.text('测试企业'), findsOneWidget);
  });

  testWidgets('编辑客户电话空串提交清空且缺省保持原值', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final open = controller.open(1, isFounder: true);
    repository.pending[1]!.complete(
      const CustomerView(
        id: 1,
        name: '电话客户',
        type: CustomerType.enterprise,
        contact: CustomerProjection((
          contactName: 'Alice',
          contactPhone: '13800000000',
        )),
      ),
    );
    await open;
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(controller: controller, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, '电话客户改');
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(
      repository.updates.single.contactPhone,
      isNull,
      reason: '未触碰电话时 PATCH 不发送该字段',
    );
    repository.update.complete(
      const CustomerView(
        id: 1,
        name: '电话客户改',
        type: CustomerType.enterprise,
        contact: CustomerProjection((
          contactName: 'Alice',
          contactPhone: '13800000000',
        )),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).at(2), '');
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(repository.updates.last.contactPhone, '');
    repository.update.complete(
      const CustomerView(
        id: 1,
        name: '电话客户改',
        type: CustomerType.enterprise,
        contact: CustomerProjection((contactName: 'Alice', contactPhone: null)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('未填写'), findsWidgets);
  });

  testWidgets('失权和切换不串数据：迟到的详情响应无法覆盖新目标', (tester) async {
    final repository = _Repository();
    final controller = CustomerDetailController(
      repository,
      isAccessDenied: (_) => false,
    );
    addTearDown(controller.dispose);
    final first = controller.open(1, isFounder: true);
    final second = controller.open(2, isFounder: false);
    repository.pending[2]!.complete(
      const CustomerView(id: 2, name: '新客户', type: CustomerType.ordinary),
    );
    await second;
    repository.pending[1]!.complete(_customer);
    await first;
    expect(controller.view?.id, 2);
    expect(controller.canManage, isFalse);
  });
}
