import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/api/annotation_api_repository.dart';

import 'support.dart';

void main() {
  test('生成客户端发送评论真实目标及授权，不发送作者；分页映射last', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.headers['Authorization'], 'Bearer test-token');
      final row = {
        'commentId': 7,
        'comment': '正文',
        'authorName': '本人',
        'creatorId': 42,
        'createdAt': '2026-10-22T00:00:00.000Z',
      };
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map;
        expect(body, {'comment': '正文', 'targetId': 8, 'targetType': 'JOURNAL'});
        return jsonResponse(row);
      }
      expect(request.url.queryParameters['targetType'], 'JOURNAL');
      expect(request.url.queryParameters['page'], '0');
      return jsonResponse({
        'items': [row],
        'last': true,
        'page': 0,
        'size': 20,
        'total': 1,
      });
    });
    addTearDown(harness.dispose);
    final repo = AnnotationApiRepository(await harness.build());
    expect((await repo.publish(AnnotationTarget.journal, 8, '正文')).body, '正文');
    final page = await repo.comments(AnnotationTarget.journal, 8, 0);
    expect(page.last, isTrue);
    expect(page.items.single.body, '正文');
  });
  test('标签资格与顺序来自服务端，标记不调用日志或任务保存', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path.endsWith('tag-editable')) return jsonResponse(false);
      expect(request.method, anyOf('PUT', 'DELETE'));
      expect(request.url.path, '/api/targets/TASK/8/tags/9');
      expect(request.body, isEmpty, reason: '标签写入不发送部门或负责人等载荷');
      return jsonResponse([
        {'tagId': 4, 'content': '先选', 'colorTagHex': '#112233'},
        {'tagId': 9, 'content': '后选', 'colorTagHex': '#445566'},
      ]);
    });
    addTearDown(harness.dispose);
    final repo = AnnotationApiRepository(await harness.build());
    expect(await repo.editable(AnnotationTarget.task, 8), isFalse);
    expect(
      (await repo.mark(AnnotationTarget.task, 8, 9, true)).map((t) => t.id),
      [4, 9],
    );
    await repo.mark(AnnotationTarget.task, 8, 9, false);
    expect(harness.requests.length, 3);
  });
}
