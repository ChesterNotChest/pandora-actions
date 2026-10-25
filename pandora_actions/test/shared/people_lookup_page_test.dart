import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

class DirectoryFake implements PeopleLookupRepository {
  final queries = <String>[];
  Future<List<PeopleLookupRow>> Function(String keyword)? search;
  bool fail = false;
  int invalidations = 0;
  @override
  void invalidate() {
    invalidations++;
  }

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    queries.add('${location.key}/$keyword');
    if (fail) throw StateError('failed');
    if (keyword.isNotEmpty && search != null) {
      return search!(keyword);
    }
    if (location.level == PeopleLookupLevel.root) {
      return const [
        PeopleLookupRow.group(
          label: '研发部',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.department,
            id: 'd1',
            label: '研发部',
          ),
        ),
      ];
    }
    if (location.level == PeopleLookupLevel.department) {
      return const [
        PeopleLookupRow.group(
          label: '研发组',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.team,
            id: 't1',
            label: '研发组',
          ),
        ),
      ];
    }
    return [
      PeopleLookupRow.person(
        const LookupPerson(
          id: '1',
          name: '张三',
          username: 'zhangsan',
          position: '员工',
        ),
      ),
      PeopleLookupRow.person(
        const LookupPerson(
          id: '1',
          name: '张三',
          username: 'zhangsan',
          position: '员工',
        ),
      ),
      PeopleLookupRow.person(
        const LookupPerson(
          id: '2',
          name: '李四',
          username: 'lisi',
          position: '员工',
        ),
      ),
    ];
  }
}

Future<void> pumpDirectory(
  WidgetTester tester,
  DirectoryFake repo, {
  PeopleLookupScope scope = PeopleLookupScope.directory,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: PeopleLookupPage(repository: repo, scope: scope),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('逐级进入返回、限定候选去重、最底层点击人员不执行操作', (tester) async {
    final repo = DirectoryFake();
    await pumpDirectory(
      tester,
      repo,
      scope: const PeopleLookupScope(key: 'limited', allowedPersonIds: {'1'}),
    );
    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('研发组'));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('李四'), findsNothing);
    final requests = repo.queries.length;
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(repo.queries.length, requests);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('研发组'), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('研发部'), findsOneWidget);
  });
  testWidgets('迟到搜索响应不能覆盖新查询，失败不冒充空结果并可重试', (tester) async {
    final repo = DirectoryFake();
    final pending = Completer<List<PeopleLookupRow>>();
    repo.search = (keyword) => keyword == 'old'
        ? pending.future
        : Future.value([
            PeopleLookupRow.person(
              const LookupPerson(
                id: '2',
                name: '新结果',
                username: 'new',
                position: '员工',
              ),
            ),
          ]);
    await pumpDirectory(tester, repo);
    await tester.enterText(find.byType(TextField), 'old');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'new');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    pending.complete([
      PeopleLookupRow.person(
        const LookupPerson(
          id: '1',
          name: '旧结果',
          username: 'old',
          position: '员工',
        ),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    expect(find.text('旧结果'), findsNothing);
    repo.fail = true;
    await tester.enterText(find.byType(TextField), 'failed');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('人员信息读取失败，请重试。'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
