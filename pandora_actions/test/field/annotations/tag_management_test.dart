import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/tag_management_page.dart';

import 'annotation_sections_test.dart' show FakeAnnotations;

class _ManagedAnnotations extends FakeAnnotations {
  List<TagLabel> definitions = const [TagLabel(1, '已有标签', '#112233')];
  bool failSave = false;
  int deletes = 0;
  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async =>
      AnnotationPage(definitions, true);
  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) async {
    if (failSave) throw AppFailure.network();
    final saved = TagLabel(id ?? 2, name, hex);
    definitions = [...definitions.where((t) => t.id != saved.id), saved];
    return saved;
  }

  @override
  Future<void> deleteTag(int id) async {
    deletes++;
    definitions = definitions.where((t) => t.id != id).toList();
  }
}

void main() {
  Widget host(_ManagedAnnotations repo, String role) => MaterialApp(
    home: FieldPageDependenciesScope(
      dependencies: FieldPageDependencies(
        session: AuthSession(
          endpoint: ClientEndpoint.field,
          token: 'test',
          issuedAt: DateTime.utc(2026),
          user: SessionUser(
            id: '1',
            username: 'me',
            displayName: '本人',
            positionName: role,
          ),
        ),
      ),
      child: TagManagementPage(repository: repo),
    ),
  );
  testWidgets('创始人在App创建任意HEX标签并可编辑', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '新标签');
    await tester.enterText(find.byType(TextField).at(1), '#a1b2c3');
    await tester.pump();
    expect(find.byType(Slider), findsNWidgets(3));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repo.definitions.last.hex, '#A1B2C3');
    expect(find.text('新标签'), findsOneWidget);
    await tester.tap(find.text('新标签'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      '新标签',
    );
    await tester.enterText(find.byType(TextField).at(1), '#445566');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(repo.definitions.last.hex, '#445566');
  });
  testWidgets('非创始人禁止管理，职位变化后立即收起动作', (tester) async {
    final repo = _ManagedAnnotations();
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    expect(find.text('新建标签'), findsOneWidget);
    await tester.pumpWidget(host(repo, '管理员'));
    await tester.pumpAndSettle();
    expect(find.text('新建标签'), findsNothing);
    expect(find.text('当前账号不能管理标签。'), findsOneWidget);
    expect(repo.deletes, 0);
  });
  testWidgets('保存失败保留表单和颜色，删除必须确认影响', (tester) async {
    final repo = _ManagedAnnotations()..failSave = true;
    await tester.pumpWidget(host(repo, '创始人'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已有标签'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '草稿名称');
    await tester.enterText(find.byType(TextField).at(1), '#FFFFFF');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      '草稿名称',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      '#FFFFFF',
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('删除标签'));
    await tester.pumpAndSettle();
    expect(find.text('将解除所有任务与日志的此标签标记，保留任务与日志内容。'), findsOneWidget);
    expect(repo.deletes, 0);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(repo.deletes, 1);
    expect(find.text('已有标签'), findsNothing);
  });
}
