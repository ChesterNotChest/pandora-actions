import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_sections.dart';
import 'package:pandora_actions/field/features/annotations/tag_labels.dart';

class FakeAnnotations implements AnnotationRepository {
  List<TargetComment> rows = [];
  List<TagLabel> chosen = [];
  bool canEdit = true, failRead = false, uncertainPublish = false;
  int writes = 0;
  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async {
    if (failRead) throw AppFailure.network();
    return AnnotationPage(rows, true);
  }

  @override
  Future<TargetComment> publish(
    AnnotationTarget type,
    int id,
    String body,
  ) async {
    writes++;
    if (uncertainPublish) throw AppFailure.network();
    final row = TargetComment(
      id: rows.length + 1,
      body: body,
      author: '本人',
      createdAt: DateTime.utc(2026, 10, 22),
    );
    rows = [...rows, row];
    return row;
  }

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      chosen;
  @override
  Future<bool> editable(AnnotationTarget type, int id) async => canEdit;
  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async => const AnnotationPage(
    [TagLabel(1, 'A', '#112233'), TagLabel(2, 'B', '#445566')],
    true,
  );
  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async {
    if (add) {
      chosen = [...chosen, TagLabel(tag, tag == 1 ? 'A' : 'B', '#112233')];
    } else {
      chosen = chosen.where((t) => t.id != tag).toList();
    }
    return chosen;
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) async =>
      TagLabel(id ?? 3, name, hex);
  @override
  Future<void> deleteTag(int id) async {}
}

class _PendingAnnotations extends FakeAnnotations {
  final pending = Completer<TargetComment>();
  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) {
    writes++;
    return pending.future;
  }
}

class _PagedAnnotations extends FakeAnnotations {
  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async {
    if (failRead) throw AppFailure.network();
    return AnnotationPage(
      page == 0 ? rows.take(1).toList() : rows.skip(1).toList(),
      page > 0,
    );
  }
}

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('日志新评论独立标记，刷新失败保留，翻页纳入服务端顺序且去重', (tester) async {
    final repo = _PagedAnnotations()
      ..rows = [
        TargetComment(
          id: 1,
          body: '旧评论',
          author: '甲',
          createdAt: DateTime.utc(2026),
        ),
      ];
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新评论');
    await tester.pump();
    await tester.tap(find.text('发表'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(find.text('已发表'), findsOneWidget);
    expect(find.text('新评论'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('新评论')).dy,
      lessThan(tester.getTopLeft(find.text('旧评论')).dy),
    );
    repo.failRead = true;
    await tester.tap(find.byTooltip('刷新评论'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(find.text('已发表'), findsOneWidget);
    expect(find.text('新评论'), findsOneWidget);
    expect(repo.writes, 1);
    repo.failRead = false;
    await tester.tap(find.text('更多评论'));
    await tester.pumpAndSettle();
    expect(find.text('已发表'), findsNothing);
    expect(find.text('新评论'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('旧评论')).dy,
      lessThan(tester.getTopLeft(find.text('新评论')).dy),
    );
    expect(find.byType(Divider), findsOneWidget);
    expect(repo.writes, 1);
  });

  testWidgets('任务多行标签保持原有零行间距', (tester) async {
    final repo = FakeAnnotations()
      ..chosen = const [
        TagLabel(1, 'A', '#112233'),
        TagLabel(2, 'B', '#445566'),
      ];
    await tester.pumpWidget(
      host(
        SizedBox(
          width: 150,
          child: TargetTagSection(
            type: AnnotationTarget.task,
            targetId: 12,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final wrap = tester.widget<Wrap>(
      find
          .descendant(
            of: find.byType(TargetTagSection),
            matching: find.byType(Wrap),
          )
          .first,
    );
    expect(wrap.runSpacing, 0);
    expect(
      tester.getTopLeft(find.byType(TagLabels).last).dy,
      greaterThan(tester.getTopLeft(find.byType(TagLabels).first).dy),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留', (tester) async {
    final repo = FakeAnnotations()..uncertainPublish = true;
    repo.rows = [
      TargetComment(
        id: 1,
        body: '第一条',
        author: '甲',
        createdAt: DateTime.utc(2026),
      ),
      TargetComment(
        id: 2,
        body: '第二条',
        author: '乙',
        createdAt: DateTime.utc(2026),
      ),
    ];
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('评论区'), findsOneWidget);
    expect(find.text('发表评论'), findsNothing);
    expect(find.byTooltip('刷新评论'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    final input = find.byKey(const Key('journal-comment-input'));
    await tester.enterText(input, '评论草稿');
    await tester.pump();
    expect(find.text('4/1000000'), findsOneWidget);
    final publish = find.widgetWithText(TextButton, '发表');
    await tester.ensureVisible(publish);
    expect(
      tester.getRect(find.text('4/1000000')).center.dy,
      closeTo(tester.getRect(publish).center.dy, 1),
    );
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(tester.widget<TextField>(input).controller!.text, '评论草稿');
    expect(find.text('发送结果未确认，请先刷新评论核对。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('日志标签等宽两列，添加入口仍遵循权限且选择可用', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = FakeAnnotations()
      ..chosen = const [
        TagLabel(1, 'A', '#112233'),
        TagLabel(2, 'B', '#445566'),
      ];
    await tester.pumpWidget(
      host(
        TargetTagSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getRect(find.byKey(const ValueKey('journal-tag-1')));
    final b = tester.getRect(find.byKey(const ValueKey('journal-tag-2')));
    expect(a.width, b.width);
    final available = tester
        .getSize(
          find.descendant(
            of: find.byType(TargetTagSection),
            matching: find.byType(Wrap),
          ),
        )
        .width;
    expect(a.width + b.width + 8, closeTo(available, 1));
    final tagA = tester.getTopLeft(find.text('A'));
    final tagB = tester.getTopLeft(find.text('B'));
    expect(tagA.dy, tagB.dy);
    expect(tagB.dx - tagA.dx, closeTo(a.width + 8, 1));
    expect(find.byTooltip('添加标签'), findsOneWidget);
    await tester.tap(find.byTooltip('添加标签'));
    await tester.pumpAndSettle();
    expect(find.text('选择标签'), findsOneWidget);
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'A')).enabled,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('无标签只读日志显示暂无标签且没有编辑入口', (tester) async {
    final repo = FakeAnnotations()..canEdit = false;
    await tester.pumpWidget(
      host(
        TargetTagSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('暂无标签'), findsOneWidget);
    expect(find.text('选择标签'), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('超过旧2000上限的评论仍可正常发表', (tester) async {
    final repo = FakeAnnotations();
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.task,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = List.filled(2001, 'a').join();
    await tester.enterText(find.byType(TextField), body);
    await tester.pump();
    await tester.ensureVisible(find.text('发表评论'));
    await tester.tap(find.text('发表评论'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(repo.rows.single.body, body);
  });
  testWidgets('提交在途禁止再次发表或编辑输入', (tester) async {
    final repo = _PendingAnnotations();
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.task,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '只发送一次');
    await tester.pump();
    await tester.tap(find.text('发表评论'));
    await tester.pump();
    expect(repo.writes, 1);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '提交中…'))
          .onPressed,
      isNull,
    );
    repo.pending.complete(
      TargetComment(
        id: 9,
        body: '只发送一次',
        author: '本人',
        createdAt: DateTime.utc(2026),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(find.text('已发表'), findsOneWidget);
  });
  testWidgets('发布成功但刷新失败仍展示已发表，输入已清除且不自动重发', (tester) async {
    final repo = FakeAnnotations();
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.task,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '保存评论');
    await tester.pump();
    repo.failRead = true;
    await tester.tap(find.text('发表评论'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(find.text('已发表'), findsOneWidget);
    expect(find.text('保存评论'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });
  testWidgets('结果未知保留输入并提示核对，不自动重发', (tester) async {
    final repo = FakeAnnotations()..uncertainPublish = true;
    await tester.pumpWidget(
      host(
        CommentSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '保留草稿');
    await tester.pump();
    await tester.tap(find.text('发表'));
    await tester.pumpAndSettle();
    expect(repo.writes, 1);
    expect(find.text('发送结果未确认，请先刷新评论核对。'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '保留草稿',
    );
  });
  for (final type in AnnotationTarget.values) {
    testWidgets('${type.name}本人及他人评论均无删除入口，新发表后仍不可删除', (tester) async {
      final repo = FakeAnnotations()
        ..rows = [
          TargetComment(
            id: 1,
            body: '本人已有评论',
            author: '本人',
            createdAt: DateTime.utc(2026),
          ),
          TargetComment(
            id: 2,
            body: '他人评论',
            author: '同事',
            createdAt: DateTime.utc(2026),
          ),
        ];
      await tester.pumpWidget(
        host(CommentSection(type: type, targetId: 12, repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.text('本人已有评论'), findsOneWidget);
      expect(find.text('他人评论'), findsOneWidget);
      expect(find.textContaining('删除'), findsNothing);
      await tester.enterText(find.byType(TextField), '新发表的评论');
      await tester.ensureVisible(
        find.text(type == AnnotationTarget.journal ? '发表' : '发表评论'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(type == AnnotationTarget.journal ? '发表' : '发表评论'),
      );
      await tester.pumpAndSettle();
      expect(repo.writes, 1);
      expect(find.text('新发表的评论'), findsWidgets);
      expect(find.textContaining('删除'), findsNothing);
    });
  }
  testWidgets('无编辑资格时仅展示标签，保持服务端顺序', (tester) async {
    final repo = FakeAnnotations()
      ..canEdit = false
      ..chosen = const [
        TagLabel(2, 'B', '#445566'),
        TagLabel(1, 'A', '#112233'),
      ];
    await tester.pumpWidget(
      host(
        TargetTagSection(
          type: AnnotationTarget.journal,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('选择标签'), findsNothing);
    expect(
      tester.getTopLeft(find.text('B')).dx,
      lessThan(tester.getTopLeft(find.text('A')).dx),
    );
    expect(find.byTooltip('添加标签'), findsNothing);
    expect(find.byTooltip('移除标签 B'), findsNothing);
    expect(find.byTooltip('移除标签 A'), findsNothing);
  });
  testWidgets('连续选择多标签，移除首个再添加时排在末尾', (tester) async {
    final repo = FakeAnnotations();
    await tester.pumpWidget(
      host(
        TargetTagSection(
          type: AnnotationTarget.task,
          targetId: 12,
          repository: repo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> choose(String name) async {
      await tester.tap(find.text('选择标签'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, name));
      await tester.pumpAndSettle();
    }

    await choose('A');
    await choose('B');
    expect(repo.chosen.map((t) => t.id), [1, 2]);
    await tester.tap(find.byTooltip('移除标签 A'));
    await tester.pumpAndSettle();
    expect(repo.chosen.map((t) => t.id), [2]);
    await choose('A');
    final labels = tester
        .widgetList<TagLabels>(find.byType(TagLabels))
        .toList();
    expect(labels.expand((label) => label.tags).map((tag) => tag.content), [
      'B',
      'A',
    ]);
    expect(repo.writes, 0);
  });
}
