import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/shared/avatar/avatar_rules.dart';

import '../support/avatar_test_support.dart';

void main() {
  test('真实 PNG/JPEG 文件头通过；文本与超限文件被拒绝', () {
    final Uint8List png = testAvatarPng();
    expect(AvatarRules.validate(png), isNull);
    expect(
      AvatarRules.validate(
        Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]),
      ),
      isNull,
    );

    expect(
      AvatarRules.validate(Uint8List.fromList('not-an-image'.codeUnits)),
      '只支持 PNG 或 JPEG 图片',
    );
    expect(
      AvatarRules.validate(Uint8List(AvatarRules.maxBytes + 1)),
      '头像不能超过 2 MiB',
    );
    expect(AvatarRules.validate(Uint8List(0)), '请选择 PNG 或 JPEG 图片');
  });
}
