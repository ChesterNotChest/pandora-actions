import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_validation.dart';

/// 校验口径依据 Q-97 已确认边界：
/// 姓名必填、trim 后最多 64 个 Unicode 代码点；电话可空、trim 后最多 32 个代码点；
/// 年龄可空、非空时为 0–150 的整数；MBTI 保持真实 16 型。
void main() {
  group('姓名', () {
    test('必填：trim 后为空被拒绝', () {
      expect(PersonnelValidation.validateName(''), isNotNull);
      expect(PersonnelValidation.validateName('   '), isNotNull);
      expect(PersonnelValidation.validateName('张三'), isNull);
    });

    test('不允许换行与控制字符（单行结构检查）', () {
      expect(PersonnelValidation.validateName('张\n三'), isNotNull);
      expect(PersonnelValidation.validateName('张\u0000三'), isNotNull);
    });

    test('trim 后最多 64 个 Unicode 代码点', () {
      final String exactly64 = List<String>.filled(64, '张').join();
      final String tooLong65 = List<String>.filled(65, '张').join();

      expect(PersonnelValidation.validateName('  $exactly64  '), isNull);
      expect(PersonnelValidation.validateName(tooLong65), isNotNull);

      // emoji 各占 1 个代码点、2 个 UTF-16 代码单元；长度必须按代码点统计。
      final String emoji64 = List<String>.filled(64, '😀').join();
      expect(emoji64.length, 128);
      expect(PersonnelValidation.validateName(emoji64), isNull);
      expect(
        PersonnelValidation.validateName(List<String>.filled(65, '😀').join()),
        isNotNull,
      );
    });
  });

  group('年龄', () {
    test('可留空', () {
      expect(PersonnelValidation.validateAge(''), isNull);
      expect(PersonnelValidation.validateAge('   '), isNull);
      expect(PersonnelValidation.parseAge(''), isNull);
    });

    test('填写时必须是 0–150 的整数', () {
      for (final String invalid in <String>[
        '三十',
        '12.5',
        '-1',
        '+3',
        '151',
        '99999',
      ]) {
        expect(
          PersonnelValidation.validateAge(invalid),
          isNotNull,
          reason: '$invalid 应被拒绝',
        );
      }
      for (final String valid in <String>['0', '30', '150']) {
        expect(
          PersonnelValidation.validateAge(valid),
          isNull,
          reason: '$valid 应通过',
        );
      }
    });

    test('解析边界并与 0 合法值保持一致', () {
      expect(PersonnelValidation.parseAge('0'), 0);
      expect(PersonnelValidation.parseAge('150'), 150);
      expect(PersonnelValidation.parseAge('-1'), isNull);
      expect(PersonnelValidation.parseAge('151'), isNull);
      expect(PersonnelValidation.parseAge('99999'), isNull);
      expect(PersonnelValidation.parseAge(' 42 '), 42);
      expect(PersonnelValidation.parseAge('4a'), isNull);
    });
  });

  group('职位', () {
    test('必填且取五值之一', () {
      expect(PersonnelValidation.validatePosition(null), isNotNull);
      for (final PositionName position in PositionName.values) {
        expect(PersonnelValidation.validatePosition(position), isNull);
      }
    });
  });

  group('电话号码 —— 文本保真', () {
    test('可留空', () {
      expect(PersonnelValidation.validatePhone(''), isNull);
      expect(PersonnelValidation.validatePhone('   '), isNull);
    });

    test('保留前导零、国际区号与常见分隔符，不做整数转换', () {
      const String leadingZero = '0000-1234 5678';
      const String withCountryCode = '+86 138 0013 8000';
      expect(PersonnelValidation.validatePhone(leadingZero), isNull);
      expect(PersonnelValidation.validatePhone(withCountryCode), isNull);
      expect(PersonnelValidation.validatePhone('(010)12345678'), isNull);
      // 校验只判结构，不改写原值。
      expect(leadingZero, '0000-1234 5678');
      expect(withCountryCode, '+86 138 0013 8000');
    });

    test('trim 后最多 32 个 Unicode 代码点', () {
      final String exactly32 = List<String>.filled(32, '1').join();
      final String tooLong33 = List<String>.filled(33, '1').join();

      expect(PersonnelValidation.validatePhone('  $exactly32  '), isNull);
      expect(PersonnelValidation.validatePhone(tooLong33), isNotNull);

      final String emoji32 = List<String>.filled(32, '😀').join();
      expect(emoji32.length, 64);
      expect(PersonnelValidation.validatePhone(emoji32), isNull);
      expect(
        PersonnelValidation.validatePhone(List<String>.filled(33, '😀').join()),
        isNotNull,
      );
    });

    test('非空时拒绝换行与控制字符', () {
      expect(PersonnelValidation.validatePhone('010\n1234'), isNotNull);
      expect(PersonnelValidation.validatePhone('010\u00001234'), isNotNull);
    });
  });

  group('MBTI', () {
    test('未填写允许留空', () {
      expect(PersonnelValidation.validateMbti(null), isNull);
      expect(PersonnelValidation.validateMbtiText(''), isNull);
    });

    test('标准 16 型全部合法（不假限制）', () {
      for (final MbtiType type in MbtiType.values) {
        expect(PersonnelValidation.validateMbti(type), isNull);
        expect(PersonnelValidation.validateMbtiText(type.label), isNull);
      }
    });

    test('枚举外写法被拒绝并给出可读提示', () {
      expect(PersonnelValidation.validateMbtiText('INTJ-T'), isNotNull);
      expect(PersonnelValidation.validateMbtiText('未知'), isNotNull);
    });
  });

  group('表单汇总校验', () {
    test('姓名、电话与年龄边界错误汇总到对应字段', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: List<String>.filled(65, '张').join(),
            age: '151',
            position: PositionName.staff,
            phone: List<String>.filled(33, '1').join(),
          );

      expect(errors.keys, contains(PersonnelField.name));
      expect(errors.keys, contains(PersonnelField.age));
      expect(errors.keys, contains(PersonnelField.phone));
    });

    test('字段留空与边界值可共同通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: List<String>.filled(64, '张').join(),
            age: '',
            position: PositionName.staff,
            phone: List<String>.filled(32, '1').join(),
            mbti: MbtiType.intj,
          );
      expect(errors, isEmpty);
    });

    test('逐字段汇总错误', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: '',
            age: 'x',
            position: null,
            phone: '',
          );
      expect(
        errors.keys,
        containsAll(<PersonnelField>[
          PersonnelField.name,
          PersonnelField.age,
          PersonnelField.position,
        ]),
      );
      expect(
        errors.containsKey(PersonnelField.phone),
        isFalse,
        reason: '电话留空不是错误',
      );
    });

    test('姓名 + 职位 + 合法年龄（电话留空）时通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: '张三',
            age: '30',
            position: PositionName.staff,
            phone: '',
            mbti: MbtiType.intj,
          );
      expect(errors, isEmpty);
    });

    test('年龄与 MBTI 都留空时同样通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: '张三',
            age: '',
            position: PositionName.staff,
            phone: '',
          );
      expect(errors, isEmpty);
    });
  });
}
