import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_validation.dart';

/// 校验口径依据 `QUESTIONS.md` Q-97：
/// 只保留必要的输入结构检查（姓名必填、年龄非负整数、电话文本保真、真实 16 型 MBTI），
/// 未确认的长度上限 / 数值上限 / 可空规则**不**在前端自行阻断。
void main() {
  group('姓名', () {
    test('必填', () {
      expect(PersonnelValidation.validateName(''), isNotNull);
      expect(PersonnelValidation.validateName('   '), isNotNull);
      expect(PersonnelValidation.validateName('张三'), isNull);
    });

    test('不允许换行与控制字符（单行结构检查）', () {
      expect(PersonnelValidation.validateName('张\n三'), isNotNull);
      expect(PersonnelValidation.validateName('张\u0000三'), isNotNull);
    });

    test('不设长度上限（长度口径未确认，不阻断合法输入）', () {
      final String veryLong = List<String>.filled(200, '张').join();
      expect(PersonnelValidation.validateName(veryLong), isNull);
    });
  });

  group('年龄', () {
    test('可留空（可空口径未确认，不自行要求必填）', () {
      expect(PersonnelValidation.validateAge(''), isNull);
      expect(PersonnelValidation.validateAge('   '), isNull);
      expect(PersonnelValidation.parseAge(''), isNull);
    });

    test('填写时必须是非负整数', () {
      expect(PersonnelValidation.validateAge('三十'), isNotNull);
      expect(PersonnelValidation.validateAge('12.5'), isNotNull);
      expect(PersonnelValidation.validateAge('-3'), isNotNull);
      expect(PersonnelValidation.validateAge('+3'), isNotNull);
      expect(PersonnelValidation.validateAge('0'), isNull);
      expect(PersonnelValidation.validateAge('30'), isNull);
    });

    test('不设上限（数值上限未确认，不阻断合法输入）', () {
      expect(PersonnelValidation.validateAge('151'), isNull);
      expect(PersonnelValidation.validateAge('99999'), isNull);
      expect(PersonnelValidation.parseAge('99999'), 99999);
    });

    test('解析为整数', () {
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

    test('不限制字符集与长度（未确认口径不阻断合法输入）', () {
      expect(PersonnelValidation.validatePhone('010-1234 ext. 5'), isNull);
      expect(PersonnelValidation.validatePhone('010-ABCD'), isNull);
      final String veryLong = List<String>.filled(64, '1').join();
      expect(PersonnelValidation.validatePhone(veryLong), isNull);
    });

    test('单行结构检查：不接受换行与控制字符', () {
      expect(PersonnelValidation.validatePhone('010\n1234'), isNotNull);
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
    test('逐字段汇总错误（仅结构检查）', () {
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
