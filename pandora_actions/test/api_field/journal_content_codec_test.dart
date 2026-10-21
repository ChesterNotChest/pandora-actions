import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

void main() {
  group('JournalContentCodec：单一正文 v2', () {
    test('正文、引用、日期、空格换行、中文 emoji 逐字 roundtrip', () {
      final JournalDraft original = JournalDraft(
        body:
            '  第一行保留前后空格  \r\n'
            '## 当天工作\n'
            '<!-- pandora-journal:v1 worked=99 plan=99 refs=e30 -->\n'
            '\n\n## 后续计划\n（用户正文里也有分隔符）\n'
            '中文😀 emoji 🚀 末尾空格   ',
        references: <JournalTaskRef>[
          JournalTaskRef(
            taskId: '123',
            title: '标题含换行\n与 ] 括号 [ 😀',
            status: TaskStatus.ongoing,
            startDate: DateTime(2026, 9, 1),
            endDate: DateTime(2026, 9, 5),
          ),
          JournalTaskRef(
            taskId: '456',
            title: '未知状态任务 🚀',
            unknownStatusLabel: '已暂停',
          ),
        ],
      );

      final String encoded = JournalContentCodec.encode(original);
      final JournalDraft decoded = JournalContentCodec.decode(encoded);

      expect(decoded.body, original.body);
      expect(decoded.references.length, 2);
      expect(decoded.references[0].taskId, '123');
      expect(decoded.references[0].title, '标题含换行\n与 ] 括号 [ 😀');
      expect(decoded.references[0].status, TaskStatus.ongoing);
      expect(decoded.references[0].startDate, DateTime(2026, 9, 1));
      expect(decoded.references[0].endDate, DateTime(2026, 9, 5));
      expect(decoded.references[1].taskId, '456');
      expect(decoded.references[1].status, isNull);
      expect(decoded.references[1].unknownStatusLabel, '已暂停');
      expect(encoded.startsWith(original.body), isTrue);
      expect(encoded, isNot(startsWith('## 当天工作')));
      expect(encoded.endsWith('-->'), isTrue);
    });

    test('正文里出现伪造 v2 尾部也按正文原样保留', () {
      final String body =
          '纯正文 😀\n\n'
          '<!-- pandora-journal:v2 body=3 refs= hash=deadbeef -->';
      final String encoded = JournalContentCodec.encode(
        JournalDraft(
          body: body,
          references: <JournalTaskRef>[
            JournalTaskRef(taskId: '1', title: '任务一'),
          ],
        ),
      );
      final JournalDraft decoded = JournalContentCodec.decode(encoded);
      expect(decoded.body, body);
      expect(decoded.references.single.taskId, '1');
    });

    test('无引用时仍以无标题正文保存并可 roundtrip', () {
      const JournalDraft original = JournalDraft(
        body: '只写正文。\n\n## 引用任务只是我写的小标题\n😀',
      );
      final String encoded = JournalContentCodec.encode(original);
      final JournalDraft decoded = JournalContentCodec.decode(encoded);
      expect(decoded.body, original.body);
      expect(decoded.references, isEmpty);
      expect(encoded, isNot(contains('## 当天工作\n')));
      expect(encoded, isNot(contains('## 后续计划\n')));
    });

    test('空白正文也按原样保存（不是空串时仍保留引用）', () {
      const JournalDraft original = JournalDraft(
        body: '   \n',
        references: <JournalTaskRef>[JournalTaskRef(taskId: '1', title: '任务一')],
      );
      final JournalDraft decoded = JournalContentCodec.decode(
        JournalContentCodec.encode(original),
      );
      expect(decoded.body, '   \n');
      expect(decoded.references.single.taskId, '1');
    });
  });

  group('JournalContentCodec：旧 v1 兼容', () {
    test('两段旧原文无损合并为单一正文，plan 与引用都不丢', () {
      const String worked = '旧工作原文';
      const String plan = '旧计划原文';
      final String encodedRefs = base64Url
          .encode(
            utf8.encode(
              jsonEncode(<Map<String, Object?>>[
                <String, Object?>{
                  'taskId': 't1',
                  'title': '旧任务一',
                  'status': 'ongoing',
                },
              ]),
            ),
          )
          .replaceAll('=', '');
      final String content =
          '## 当天工作\n$worked'
          '\n\n## 后续计划\n$plan'
          '\n\n## 引用任务\n- 旧任务一（任务 #t1）'
          '\n\n<!-- pandora-journal:v1 worked=${worked.length} plan=${plan.length} refs=$encodedRefs -->';

      final JournalDraft decoded = JournalContentCodec.decode(content);

      expect(decoded.body, contains(worked));
      expect(decoded.body, contains(plan));
      expect(decoded.references.single.taskId, 't1');
      expect(decoded.references.single.title, '旧任务一');
      expect(decoded.references.single.status, TaskStatus.ongoing);
      expect(decoded.body, isNot(startsWith('## 当天工作')));
    });

    test('v2 引用元数据损坏：拒绝解码并保留整篇 raw，避免下次保存抹掉引用', () {
      final JournalDraft valid = JournalDraft(
        body: '正文',
        references: <JournalTaskRef>[
          JournalTaskRef(taskId: 't1', title: '任务一'),
        ],
      );
      final String content = JournalContentCodec.encode(valid)
          .replaceFirst(RegExp(r'refs=[A-Za-z0-9_-]+'), 'refs=not-json');
      final JournalDraft decoded = JournalContentCodec.decode(content);
      expect(decoded.body, content);
      expect(decoded.references, isEmpty);
    });

    test('v1 引用元数据损坏：整篇 raw，不静默丢引用或尾部', () {
      const String content =
          '## 当天工作\n工作\n\n## 后续计划\n计划'
          '\n\n<!-- pandora-journal:v1 worked=2 plan=2 refs=not-json -->';
      final JournalDraft decoded = JournalContentCodec.decode(content);
      expect(decoded.body, content);
      expect(decoded.references, isEmpty);
    });

    test('v1 plan 之后若有多余用户尾部而不是旧生成引用段，整篇 raw', () {
      const String content =
          '## 当天工作\n工作\n\n## 后续计划\n计划\n\n这是 plan 之后用户另外写的尾巴'
          '\n\n<!-- pandora-journal:v1 worked=2 plan=2 refs= -->';
      final JournalDraft decoded = JournalContentCodec.decode(content);
      expect(decoded.body, content);
    });

    test('v1 元数据长度超长或畸形不抛异常，整篇 raw', () {
      const String huge =
          '## 当天工作\n工作\n\n## 后续计划\n计划'
          '\n\n<!-- pandora-journal:v1 worked=999999999999999999999999999 plan=2 refs= -->';
      const String malformed =
          '普通正文\n\n<!-- pandora-journal:v1 worked=2 plan=2 refs= -->';
      expect(JournalContentCodec.decode(huge).body, huge);
      expect(JournalContentCodec.decode(malformed).body, malformed);
    });

    test('普通旧原文/仿标记整篇作为正文，不被固定标题拆分', () {
      const String legacy = '旧日志原文\n\n这里没有编码头\n## 后续计划只是作者写的标题\n';
      final JournalDraft decoded = JournalContentCodec.decode(legacy);
      expect(decoded.body, legacy);
      expect(decoded.references, isEmpty);

      const String fakeMarker =
          '纯正文\n\n<!-- pandora-journal:v2 body=3 refs= hash=deadbeef -->\n继续写';
      expect(JournalContentCodec.decode(fakeMarker).body, fakeMarker);
    });

    test('v2 超长 body 声明不抛异常，整篇 raw', () {
      const String content =
          '正文\n\n<!-- pandora-journal:v2 body=999999999999999999999999 refs= hash=deadbeef -->';
      expect(JournalContentCodec.decode(content).body, content);
    });

    test('带中文/emoji 的旧引用元数据仍可无损读取', () {
      final String refs = base64Url
          .encode(
            utf8.encode(
              jsonEncode(<Map<String, Object?>>[
                <String, Object?>{
                  'taskId': 't-emoji',
                  'title': '需求评审 🚀',
                  'status': 'pendingReview',
                },
              ]),
            ),
          )
          .replaceAll('=', '');
      const String worked = '旧正文';
      const String plan = '旧计划';
      final String content =
          '## 当天工作\n$worked\n\n## 后续计划\n$plan'
          '\n\n<!-- pandora-journal:v1 worked=${worked.length} plan=${plan.length} refs=$refs -->';

      final JournalDraft decoded = JournalContentCodec.decode(content);
      expect(decoded.body, '$worked\n\n$plan');
      expect(decoded.references.single.title, '需求评审 🚀');
      expect(decoded.references.single.status, TaskStatus.pendingReview);
    });
  });
}
