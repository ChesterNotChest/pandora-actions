import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/field_api_mapping.dart';
import 'package:pandora_actions/field/features/annotations/api/annotation_api_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';

import 'support.dart';

void main() {
  test('空标签与多标签映射保留名称颜色和顺序', () {
    expect(FieldApiMapping.tagLabels(null), isEmpty);
    expect(FieldApiMapping.tagLabels([]), isEmpty);
    final raw = [
      gen.TagView(tagId: 2, content: '蓝色', colorTagHex: '#1122FF'),
      gen.TagView(tagId: 1, content: '橙色', colorTagHex: '#FF8800'),
    ];
    expect(FieldApiMapping.tagLabels(raw), [
      const TagLabel(2, '蓝色', '#1122FF'),
      const TagLabel(1, '橙色', '#FF8800'),
    ]);
    expect(FieldApiMapping.firstTagHex(raw), '#1122FF');
    expect(
      () => FieldApiMapping.tagLabels([gen.TagView(tagId: 3)]),
      throwsA(isA<AppFailure>()),
    );
  });
  test('成功响应null标签可作为空列表读取', () async {
    final harness = FieldApiTestHarness((request) async => jsonResponse(null));
    final api = await harness.build();
    addTearDown(harness.dispose);
    expect(
      await AnnotationApiRepository(api).selected(AnnotationTarget.journal, 1),
      isEmpty,
    );
  });
  test('标签接口真正500仍抛错，不伪装成无标签', () async {
    final harness = FieldApiTestHarness(
      (request) async =>
          errorResponse(500, code: 'INTERNAL_ERROR', message: '服务器内部错误'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    await expectLater(
      AnnotationApiRepository(api).selected(AnnotationTarget.journal, 1),
      throwsA(isA<AppFailure>()),
    );
  });
}
