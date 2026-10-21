import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

/// 显式工具测试：用真实 [JournalContentCodec] 产出后端 golden fixture。
///
/// 该文件刻意放在 `tool/` 而不是 `test/`，不进入默认测试集。执行方式：
///
/// ```text
/// E:\flutter\bin\flutter.bat test --no-pub tool/export_report_context_fixtures_test.dart
/// ```
///
/// 它只编码页面真实草稿并解码回验，然后写入后端测试夹具；不手写 v2 尾注。
void main() {
  test('exports journal v2 golden fixtures through JournalContentCodec', () {
    final List<Map<String, Object?>> fixtures = <Map<String, Object?>>[];

    void addFixture({required String name, required JournalDraft draft}) {
      final String content = JournalContentCodec.encode(draft);
      final JournalDraft decoded = JournalContentCodec.decode(content);

      expect(decoded.body, draft.body, reason: '$name body roundtrip');
      expect(
        decoded.references.length,
        draft.references.length,
        reason: '$name reference count roundtrip',
      );
      for (int i = 0; i < draft.references.length; i++) {
        expect(
          decoded.references[i].taskId,
          draft.references[i].taskId,
          reason: '$name reference[$i].taskId roundtrip',
        );
        expect(
          decoded.references[i].title,
          draft.references[i].title,
          reason: '$name reference[$i].title roundtrip',
        );
      }

      fixtures.add(<String, Object?>{
        'name': name,
        'body': draft.body,
        'content': content,
        'taskIds': <String>[
          for (final JournalTaskRef ref in draft.references) ref.taskId,
        ],
        'references': <Map<String, Object?>>[
          for (final JournalTaskRef ref in draft.references)
            <String, Object?>{
              'taskId': ref.taskId,
              'title': ref.title,
              'status': ref.status?.name,
              if (ref.unknownStatusLabel != null)
                'unknownStatusLabel': ref.unknownStatusLabel,
              if (ref.startDate != null)
                'startDate': ref.startDate!.toIso8601String(),
              if (ref.endDate != null)
                'endDate': ref.endDate!.toIso8601String(),
            },
        ],
      });
    }

    addFixture(
      name: 'chinese_emoji_crlf',
      draft: JournalDraft(
        body:
            '第一行：中文与 emoji 😀🚀\r\n'
            '第二行保留前后空格  和 CRLF\r\n'
            '正文里伪造的标题：## 当天工作\n'
            '<!-- pandora-journal:v1 worked=1 plan=1 refs=e30 -->\n'
            '末尾 emoji 🧪  ',
        references: <JournalTaskRef>[
          JournalTaskRef(
            taskId: '7',
            title: '客户端快照标题七',
            status: TaskStatus.ongoing,
            startDate: DateTime.utc(2026, 9, 1),
            endDate: DateTime.utc(2026, 9, 5),
          ),
          JournalTaskRef(
            taskId: '8',
            title: '客户端快照标题八\n带换行与 😀',
            status: TaskStatus.closed,
            startDate: DateTime.utc(2026, 9, 2),
            endDate: DateTime.utc(2026, 9, 6),
          ),
        ],
      ),
    );

    addFixture(
      name: 'empty_body_with_refs',
      draft: JournalDraft(
        body: '',
        references: <JournalTaskRef>[
          JournalTaskRef(
            taskId: '9',
            title: '空正文时仍保留引用',
            status: TaskStatus.pendingReview,
            startDate: DateTime.utc(2026, 10, 1),
            endDate: DateTime.utc(2026, 10, 2),
          ),
        ],
      ),
    );

    addFixture(
      name: 'no_refs',
      draft: JournalDraft(body: '没有引用的正文 🚀\n第二行 CRLF 不影响尾部边界\r\n'),
    );

    addFixture(
      name: 'mixed_invalid_duplicate_truncated',
      draft: JournalDraft(
        body: '混合引用边界 😀',
        references: <JournalTaskRef>[
          JournalTaskRef(
            taskId: '1',
            title: '快照-1',
            status: TaskStatus.ongoing,
          ),
          JournalTaskRef(
            taskId: '1',
            title: '重复快照-1',
            status: TaskStatus.closed,
          ),
          JournalTaskRef(taskId: '0', title: '非法快照-0'),
          JournalTaskRef(
            taskId: '2',
            title: '快照-2',
            status: TaskStatus.ongoing,
          ),
          for (int id = 3; id <= 22; id++)
            JournalTaskRef(taskId: '$id', title: '快照-$id'),
        ],
      ),
    );

    final Map<String, Object?> document = <String, Object?>{
      'generatedBy':
          'pandora_actions/tool/export_report_context_fixtures_test.dart',
      'codec': 'JournalContentCodec.encode + JournalContentCodec.decode',
      'fixtures': fixtures,
    };

    final File output = File(
      '../pandora_server/src/com/pandora/server/tests/fixtures/journal-context-v2.json',
    );
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(document)}\n',
      encoding: utf8,
      flush: true,
    );

    expect(fixtures.length, 4);
    expect(output.existsSync(), isTrue);
    stdout.writeln('Wrote ${output.path}');
  });
}
