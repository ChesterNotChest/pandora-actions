import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';

class _Repository implements CustomerRepository {
  final submissions = <CustomerInput>[];
  final membershipSubmissions = <(String, String)>[];

  @override
  Future<CustomerPage<MembershipDefinition>> listMemberships({
    required int page,
    required int size,
  }) async => CustomerPage(items: [], page: page, size: size, total: 0);

  @override
  Future<void> saveMembership({
    int? id,
    required String name,
    required String benefitsContent,
  }) async {
    membershipSubmissions.add((name, benefitsContent));
    throw StateError('save unavailable');
  }

  @override
  Future<CustomerPage<CustomerView>> listCustomers({
    required String keyword,
    required int page,
    required int size,
  }) async => CustomerPage(items: [], page: page, size: size, total: 0);

  @override
  Future<CustomerView> createCustomer(CustomerInput input) async {
    submissions.add(input);
    throw StateError('save unavailable');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('边界输入不请求', () {
    testWidgets('会员目录输入边界、保存失败与失权', (tester) async {
      final repository = _Repository();
      Widget page(bool founder) => MaterialApp(
        home: CustomerDirectoryRoute(
          repository: repository,
          isFounder: founder,
        ),
      );
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('会员'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '新建会员'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(Form),
        matching: find.byType(EditableText),
      );
      final name = '𠮷' * CustomerFieldLimits.membershipName;
      final benefits = '益' * CustomerFieldLimits.benefitsContent;
      await tester.enterText(fields.first, '$name𠮷');
      await tester.enterText(fields.last, '$benefits益');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('最多输入 64 个字符'), findsOneWidget);
      expect(find.text('最多输入 4000 个字符'), findsOneWidget);
      expect(repository.membershipSubmissions, isEmpty);

      await tester.enterText(fields.first, name);
      await tester.enterText(fields.last, benefits);
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(repository.membershipSubmissions.single, (name, benefits));
      expect(
        tester.widget<EditableText>(fields.last).controller.text,
        benefits,
      );
      expect(find.text('会员保存失败，请重试'), findsOneWidget);

      await tester.pumpWidget(page(false));
      await tester.pumpAndSettle();
      expect(fields, findsNothing);
      final revoked = find.text('客户维护权限已失效');
      expect(revoked, findsNWidgets(2));
      expect(find.text('保存'), findsNothing);
      final back = find.widgetWithText(TextButton, '返回');
      await tester.tap(back.hitTestable());
      await tester.pumpAndSettle();
      expect(revoked, findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('会员'), findsNothing);
    });

    testWidgets('新建客户输入越界不请求，合法请求失败保留草稿', (tester) async {
      final repository = _Repository();
      await tester.pumpWidget(
        MaterialApp(
          home: CustomerDirectoryRoute(repository: repository, isFounder: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('新建客户'));
      await tester.pumpAndSettle();

      final fields = find.descendant(
        of: find.byType(Form),
        matching: find.byType(EditableText),
      );
      final name = fields.first;
      final save = find.text('保存');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('不能为空'), findsOneWidget);
      expect(repository.submissions, isEmpty);

      final maxName = '𠮷' * CustomerFieldLimits.name;
      await tester.enterText(name, '$maxName𠮷');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('最多输入 128 个字符'), findsOneWidget);
      expect(repository.submissions, isEmpty);

      await tester.enterText(name, maxName);
      final limits = [
        CustomerFieldLimits.contactName,
        CustomerFieldLimits.contactPhone,
        CustomerFieldLimits.address,
        CustomerFieldLimits.notes,
      ];
      for (final (index, limit) in limits.indexed) {
        final field = fields.at(index + 1);
        await tester.ensureVisible(field);
        await tester.enterText(field, '字' * (limit + 1));
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text('最多输入 $limit 个字符'), findsOneWidget);
        expect(repository.submissions, isEmpty);
        await tester.enterText(field, '字' * limit);
      }
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.submissions.single.name, maxName);
      expect(repository.submissions.single.contactName?.length, limits[0]);
      expect(repository.submissions.single.contactPhone?.length, limits[1]);
      expect(repository.submissions.single.address?.length, limits[2]);
      expect(repository.submissions.single.notes?.length, limits[3]);
      expect(tester.widget<EditableText>(name).controller.text, maxName);
      expect(find.text('客户保存失败，请重试'), findsOneWidget);
    });
  });
}
