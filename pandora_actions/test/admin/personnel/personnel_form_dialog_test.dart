import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_form_dialog.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_personnel_repository.dart';

void main() {
  /// 有限帧推进：转场、列表读取与微任务在有限帧内完成。
  ///
  /// 不使用 `pumpAndSettle`：只要树里存在持续动画（按钮「提交中」、光标、自动滚动），
  /// 它会一直等到超时，既不能证明行为也不能作为失败依据。
  Future<void> pumpFrames(WidgetTester tester, {int frames = 24}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<PersonnelFormController> openForm(
    WidgetTester tester,
    FakePersonnelRepository repository, {
    Personnel? editing,
    PersonnelAccess? access,
  }) async {
    final PersonnelFormController controller = PersonnelFormController(
      repository: repository,
      access: access ?? PersonnelAccess.forOperator(adminViewer),
      editing: editing,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: PaperButton(
              label: '打开表单',
              // 浮层在打开期间一直存在：不把它的 Future 交给按钮（否则按钮永久「提交中」）。
              onPressed: () => unawaited(
                showPersonnelFormDialog(
                  tester.element(find.text('打开表单')),
                  controller: controller,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开表单'));
    await pumpFrames(tester);
    return controller;
  }

  testWidgets('新建表单：只对必要的结构检查给出错误文字且不调用数据层', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    await openForm(tester, repository);

    expect(find.text('新建人员'), findsWidgets);
    expect(find.textContaining('密码由系统生成'), findsOneWidget);
    expect(find.textContaining('最多 64'), findsOneWidget);
    expect(find.textContaining('最多 32'), findsOneWidget);
    expect(find.textContaining('0–150'), findsOneWidget);

    // 空表单：姓名必填、职位必选；年龄与电话可留空（Q-97 已确认边界）。
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('请填写姓名。'), findsOneWidget);
    expect(find.text('请选择职位。'), findsOneWidget);
    expect(find.textContaining('年龄需为 0–150'), findsNothing);
    expect(find.textContaining('请填写电话号码'), findsNothing);
    expect(repository.createCallCount, 0);

    // 只有填了非整数年龄才出现年龄错误。
    await tester.enterText(find.byKey(const Key('personnel-form-age')), '二十八');
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('年龄需为 0–150 的整数。'), findsOneWidget);
    expect(repository.createCallCount, 0);
  });

  testWidgets('姓名/电话/年龄边界错误就近显示且不提交', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakePersonnelRepository repository = FakePersonnelRepository();
    final PersonnelFormController controller = await openForm(
      tester,
      repository,
    );

    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li-si',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-name')),
      List<String>.filled(65, '张').join(),
    );
    await tester.enterText(find.byKey(const Key('personnel-form-age')), '151');
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      List<String>.filled(33, '1').join(),
    );
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-name')),
        matching: find.text('姓名最多 64 个字符。'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-phone')),
        matching: find.text('电话号码最多 32 个字符。'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-age')),
        matching: find.text('年龄需为 0–150 的整数。'),
      ),
      findsOneWidget,
    );
    expect(controller.values.name.runes.length, 65);
    expect(controller.values.phone.runes.length, 33);
    expect(repository.createCallCount, 0);
  });

  testWidgets('编辑表单：预填原值、无密码字段', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    final Personnel person = testPersonnel(
      id: 'u-1',
      name: '张三',
      age: 30,
      position: PositionName.departmentHead,
      phone: '+86 010-0001',
      mbti: MbtiType.entj,
    );
    await openForm(tester, repository, editing: person);

    expect(find.textContaining('正在变更 张三'), findsOneWidget);
    // 字段原值已预填（EditableText 直接承载文本）。
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('+86 010-0001'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.textContaining('密码由系统生成'), findsOneWidget);

    final Iterable<TextField> fields = tester.widgetList<TextField>(
      find.byType(TextField),
    );
    expect(fields.where((TextField field) => field.obscureText), isEmpty);
  });

  testWidgets('取消不提交、不产生结果', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    await openForm(tester, repository);

    await tester.tap(find.text('取消'));
    await pumpFrames(tester);

    expect(find.byKey(const Key('personnel-form-name')), findsNothing);
    expect(repository.createCallCount, 0);
  });

  testWidgets('服务端字段错误回填到对应字段位置', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakePersonnelRepository repository = FakePersonnelRepository()
      ..createFailure = const PersonnelFailure(
        PersonnelFailureKind.validationFailed,
        fieldErrors: <PersonnelField, String>{PersonnelField.phone: '该号码已被占用。'},
      );
    final PersonnelFormController controller = await openForm(
      tester,
      repository,
    );

    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li-si',
    );
    await tester.enterText(find.byKey(const Key('personnel-form-name')), '李四');
    await tester.enterText(find.byKey(const Key('personnel-form-age')), '28');
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      '0000-1234',
    );
    await tester.tap(find.byKey(const Key('personnel-form-position')));
    await pumpFrames(tester);
    await tester.tap(find.text('员工').last);
    await pumpFrames(tester);

    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('该号码已被占用。'), findsOneWidget);
    expect(find.textContaining('请检查表单中标出的内容'), findsOneWidget);
    expect(find.byKey(const Key('personnel-form-name')), findsOneWidget);
    // 服务端拒绝只回填字段错误，草稿保持不变，错误显示在电话字段内。
    expect(controller.values.name, '李四');
    expect(controller.values.age, '28');
    expect(controller.values.phone, '0000-1234');
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-phone')),
        matching: find.text('该号码已被占用。'),
      ),
      findsOneWidget,
    );
  });
}
