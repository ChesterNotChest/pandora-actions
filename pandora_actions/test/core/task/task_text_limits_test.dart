import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart' as admin;
import 'package:pandora_actions/core/task/task_text_limits.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart'
    as field;

void main() {
  group('UTF-16 码元计数', () {
    test('ASCII/中文/emoji 都按 Dart String.length 计数', () {
      expect(TaskTextLimits.nameCounter(''), '0/200');
      expect(TaskTextLimits.nameCounter('abc'), '3/200');
      expect(TaskTextLimits.nameUsed('任务'), 2);
      expect(TaskTextLimits.nameCounter('😀'), '2/200');
      expect(TaskTextLimits.detailCounter(''), '0/20,000');
      expect(TaskTextLimits.detailUsed('😀'), 2);
      expect(TaskTextLimits.detailCounter('a'), '1/20,000');
    });

    test('名称/详情边界按码元严格判定，不截断半个代理对', () {
      final String nameAtLimit = '😀' * 100; // 200 UTF-16 码元
      expect(nameAtLimit.length, 200);
      expect(TaskTextLimits.nameOver(nameAtLimit), isFalse);
      expect(TaskTextLimits.nameOverflowError(nameAtLimit), isNull);
      expect(TaskTextLimits.nameCounter(nameAtLimit), '200/200');

      final String nameOver = '${nameAtLimit}a';
      expect(nameOver.length, 201);
      expect(TaskTextLimits.nameOver(nameOver), isTrue);
      expect(TaskTextLimits.nameOverflowError(nameOver), contains('201'));
      expect(nameOver.codeUnits.length, 201);
      expect(nameOver.runes.length, 101);
      expect(nameOver.startsWith('😀'), isTrue);
      expect(nameOver.endsWith('a'), isTrue);

      final String detailAtLimit = '😀' * 10000; // 20,000 UTF-16 码元
      expect(detailAtLimit.length, 20000);
      expect(TaskTextLimits.detailOver(detailAtLimit), isFalse);
      expect(TaskTextLimits.detailCounter(detailAtLimit), '20,000/20,000');

      final String detailOver = '${detailAtLimit}a';
      expect(TaskTextLimits.detailOver(detailOver), isTrue);
      expect(
        TaskTextLimits.detailOverflowError(detailOver),
        contains('20,001'),
      );
    });
  });

  test('员工端草稿校验把超限定位到名称/详情字段', () {
    final field.TaskDetailDraft overName = field.TaskDetailDraft(
      name: 'a' * 201,
      detail: '',
      startAt: DateTime.utc(2026, 9, 1),
      deadline: DateTime.utc(2026, 9, 1),
      assignees: const <field.TaskPerson>[],
    );
    expect(overName.validate()[field.TaskDraftField.name], contains('200'));

    final field.TaskDetailDraft overDetail = field.TaskDetailDraft(
      name: '任务',
      detail: 'a' * 20001,
      startAt: DateTime.utc(2026, 9, 1),
      deadline: DateTime.utc(2026, 9, 1),
      assignees: const <field.TaskPerson>[],
    );
    expect(
      overDetail.validate()[field.TaskDraftField.detail],
      contains('20,000'),
    );
  });

  test('管理端草稿校验把超限定位到名称/详情字段', () {
    final admin.TaskDraft overName = admin.TaskDraft(
      name: 'a' * 201,
      detail: '',
      startAt: DateTime.utc(2026, 9, 1),
      endAt: DateTime.utc(2026, 9, 1),
    );
    expect(
      overName.validate().errorOf(admin.TaskFormField.name),
      contains('200'),
    );

    final admin.TaskDraft overDetail = admin.TaskDraft(
      name: '任务',
      detail: 'a' * 20001,
      startAt: DateTime.utc(2026, 9, 1),
      endAt: DateTime.utc(2026, 9, 1),
    );
    expect(
      overDetail.validate().errorOf(admin.TaskFormField.detail),
      contains('20,000'),
    );
  });
}
