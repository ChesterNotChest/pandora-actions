import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_sections.dart';
import 'package:pandora_actions/field/features/annotations/initial_tag_selector.dart';

class _Tags implements AnnotationRepository, TargetTagOrderRepository {
  var current = const [
    TagLabel(1, '第一', '#123456'),
    TagLabel(2, '第二', '#654321'),
  ];
  List<int>? written;

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      current;

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => true;

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async =>
      AnnotationPage(current, true);

  @override
  Future<List<TagLabel>> reorder(
    AnnotationTarget type,
    int id,
    List<int> tags,
  ) async {
    written = tags;
    current = [
      for (final id in tags) current.firstWhere((tag) => tag.id == id),
    ];
    return current;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _from = find.byKey(const ValueKey('tag-drag-2'));
final _destination = find.byKey(const ValueKey('tag-drop-1'));

Future<void> _dragSecondBeforeFirst(WidgetTester tester) async {
  final gesture = await tester.startGesture(tester.getCenter(_from));
  await tester.pump(const Duration(milliseconds: 600));
  await gesture.moveTo(tester.getCenter(_destination));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  for (final type in AnnotationTarget.values) {
    testWidgets(type == AnnotationTarget.task ? '任务标签拖动' : '日志标签拖动', (
      tester,
    ) async {
      final repository = _Tags();
      var initial = repository.current;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setLocalState) => InitialTagSelector(
                repository: repository,
                selected: initial,
                keyPrefix: type.name,
                onChanged: (ordered) => setLocalState(() => initial = ordered),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _dragSecondBeforeFirst(tester);
      expect(initial.map((tag) => tag.id), [2, 1]);
      expect(repository.written, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TargetTagSection(
              type: type,
              targetId: 42,
              repository: repository,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _dragSecondBeforeFirst(tester);
      expect(repository.written, [2, 1]);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('tag-drop-2'))).dx,
        lessThan(tester.getTopLeft(_destination).dx),
      );
    });
  }
}
