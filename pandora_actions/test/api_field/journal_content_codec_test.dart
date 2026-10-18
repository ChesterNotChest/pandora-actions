import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

void main() {
  group('JournalContentCodec', () {
    test('两段原文、引用、空格换行与特殊分隔内容逐字 roundtrip', () {
      const JournalDraft original = JournalDraft(
        workedText:
            '  第一行保留前后空格  \r\n'
            '## 当天工作\n'
            '<!-- pandora-journal:v1 worked=99 plan=99 refs=e30 -->\n'
            '\n\n## 后续计划\n（用户正文里也有分隔符）\n',
        planText:
            '\n计划首行\n'
            '```\n## 引用任务\n- 伪造链接（任务 #999）\n```\n'
            '末尾空格   ',
        references: <JournalTaskRef>[
          JournalTaskRef(
            taskId: '123',
            title: '标题含换行\n与 ] 括号 [',
            status: TaskStatus.ongoing,
          ),
          JournalTaskRef(
            taskId: '456',
            title: '未知状态任务',
            unknownStatusLabel: '已暂停',
          ),
        ],
      );

      final String encoded = JournalContentCodec.encode(original);
      final JournalDraft decoded = JournalContentCodec.decode(encoded);

      expect(decoded.workedText, original.workedText);
      expect(decoded.planText, original.planText);
      expect(decoded.references.length, 2);
      expect(decoded.references[0].taskId, '123');
      expect(decoded.references[0].title, '标题含换行\n与 ] 括号 [');
      expect(decoded.references[0].status, TaskStatus.ongoing);
      expect(decoded.references[1].taskId, '456');
      expect(decoded.references[1].status, isNull);
      expect(decoded.references[1].unknownStatusLabel, '已暂停');
      // 人类可读：正文和引用链接都在纯文本里，元数据仅在尾部。
      expect(encoded, contains('## 当天工作'));
      expect(encoded, contains('## 后续计划'));
      expect(encoded, contains('## 引用任务'));
      expect(encoded, contains('任务 #123'));
      expect(encoded.startsWith('## 当天工作'), isTrue);
      expect(encoded.endsWith('-->'), isTrue);
    });

    test('既有普通原文按整篇当天工作兼容，不被错误拆分', () {
      const String legacy = '旧日志原文\n\n这里没有编码头\n## 后续计划只是作者写的标题\n';
      final JournalDraft decoded = JournalContentCodec.decode(legacy);
      expect(decoded.workedText, legacy);
      expect(decoded.planText, isEmpty);
      expect(decoded.references, isEmpty);
    });

    test('损坏的引用元数据不丢两段正文', () {
      final String encoded = JournalContentCodec.encode(
        const JournalDraft(
          workedText: '工作',
          planText: '计划',
          references: <JournalTaskRef>[
            JournalTaskRef(taskId: '1', title: '任务'),
          ],
        ),
      );
      final String broken = encoded.replaceFirst(
        RegExp(r'refs=[A-Za-z0-9_-]+'),
        'refs=not-json',
      );
      final JournalDraft decoded = JournalContentCodec.decode(broken);
      expect(decoded.workedText, '工作');
      expect(decoded.planText, '计划');
      expect(decoded.references, isEmpty);
    });
  });
}
