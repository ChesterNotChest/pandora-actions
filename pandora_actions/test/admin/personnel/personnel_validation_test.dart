import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_validation.dart';

/// 校验口径依据 Q-97 已确认边界与服务端 `UserService`：
/// 姓名必填、trim 后最多 64 个 Unicode 代码点；电话可空、trim 后最多 32 个代码点；
/// 身份证号可空、非空时 18 位（末位可为 X）；邮箱可空、非空时单个 `@` 的地址形状；
/// 生日可空、不晚于今天且不早于 1900-01-01；MBTI 保持真实 16 型。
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

  group('身份证号', () {
    test('可留空', () {
      expect(PersonnelValidation.validateIdCard(''), isNull);
      expect(PersonnelValidation.validateIdCard('   '), isNull);
      expect(PersonnelValidation.normalizeIdCard('  '), isEmpty);
    });

    test('18 位、前 17 位数字、末位数字或 X', () {
      expect(PersonnelValidation.validateIdCard('110101199001011234'), isNull);
      expect(PersonnelValidation.validateIdCard('11010119900101123X'), isNull);
      for (final String invalid in <String>[
        '11010119900101123', // 17 位
        '1101011990010112345', // 19 位
        '11010119900101123Y', // 末位非 X
        '11010119900101123x ' /* 归一后合法，见下一项 */,
        '11010119900101 234', // 中间空格
        '11010119900101123４', // 全角数字
      ]) {
        final String value = invalid.trim();
        // 末尾小写 x 由归一处理为 X，其余均应被拒绝。
        if (value.endsWith('x')) continue;
        expect(
          PersonnelValidation.validateIdCard(value),
          isNotNull,
          reason: '$value 应被拒绝',
        );
      }
    });

    test('末位小写 x 归一为大写 X 后合法', () {
      expect(PersonnelValidation.validateIdCard('11010119900101123x'), isNull);
      expect(
        PersonnelValidation.normalizeIdCard(' 11010119900101123x '),
        '11010119900101123X',
      );
    });
  });

  group('邮箱', () {
    test('可留空', () {
      expect(PersonnelValidation.validateEmail(''), isNull);
      expect(PersonnelValidation.validateEmail('   '), isNull);
    });

    test('单个 @ 的地址形状', () {
      for (final String valid in <String>[
        'name@example.com',
        'first.last+tag@sub.example.cn',
      ]) {
        expect(
          PersonnelValidation.validateEmail(valid),
          isNull,
          reason: '$valid 应通过',
        );
      }
      for (final String invalid in <String>[
        'abc@def', // 域名缺少点号
        'abc@def.c', // 顶级域不足两位
        'abc@@example.com',
        'abc example.com',
        ' @example.com',
      ]) {
        expect(
          PersonnelValidation.validateEmail(invalid),
          isNotNull,
          reason: '$invalid 应被拒绝',
        );
      }
    });

    test('长度上限 128', () {
      final String exactly128 = '${'a' * 116}@example.com';
      expect(exactly128.length, 128);
      expect(PersonnelValidation.validateEmail(exactly128), isNull);
      expect(
        PersonnelValidation.validateEmail('a$exactly128'),
        isNotNull,
        reason: '超过 128 应被拒绝',
      );
    });
  });

  group('生日', () {
    final DateTime today = DateTime(2026, 10, 22);

    test('可留空', () {
      expect(PersonnelValidation.validateBirthday(null, today: today), isNull);
    });

    test('不晚于今天、不早于 1900-01-01', () {
      expect(
        PersonnelValidation.validateBirthday(
          DateTime(1990, 1, 1),
          today: today,
        ),
        isNull,
      );
      expect(
        PersonnelValidation.validateBirthday(today, today: today),
        isNull,
        reason: '当天是合法生日',
      );
      expect(
        PersonnelValidation.validateBirthday(
          DateTime(2026, 10, 23),
          today: today,
        ),
        isNotNull,
        reason: '未来日期应被拒绝',
      );
      expect(
        PersonnelValidation.validateBirthday(
          DateTime(1899, 12, 31),
          today: today,
        ),
        isNotNull,
        reason: '早于下界应被拒绝',
      );
      expect(
        PersonnelValidation.validateBirthday(
          DateTime(1900, 1, 1),
          today: today,
        ),
        isNull,
      );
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
    test('姓名、身份证号、邮箱、生日与电话边界错误汇总到对应字段', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: List<String>.filled(65, '张').join(),
            idCard: '11010119900101123',
            email: 'abc@def',
            birthday: DateTime(2999, 1, 1),
            position: PositionName.staff,
            phone: List<String>.filled(33, '1').join(),
          );

      expect(errors.keys, contains(PersonnelField.name));
      expect(errors.keys, contains(PersonnelField.idCard));
      expect(errors.keys, contains(PersonnelField.email));
      expect(errors.keys, contains(PersonnelField.birthday));
      expect(errors.keys, contains(PersonnelField.phone));
    });

    test('字段留空与边界值可共同通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: List<String>.filled(64, '张').join(),
            idCard: '',
            email: '',
            birthday: null,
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
            idCard: 'x',
            email: 'x',
            position: null,
            phone: '',
          );
      expect(
        errors.keys,
        containsAll(<PersonnelField>[
          PersonnelField.name,
          PersonnelField.idCard,
          PersonnelField.email,
          PersonnelField.position,
        ]),
      );
      expect(
        errors.containsKey(PersonnelField.phone),
        isFalse,
        reason: '电话留空不是错误',
      );
      expect(
        errors.containsKey(PersonnelField.birthday),
        isFalse,
        reason: '生日留空不是错误',
      );
    });

    test('姓名 + 职位 + 合法新字段（电话留空）时通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: '张三',
            idCard: '11010119900101123X',
            email: 'zhangsan@example.com',
            birthday: DateTime(1990, 1, 1),
            position: PositionName.staff,
            phone: '',
            mbti: MbtiType.intj,
            today: DateTime(2026, 10, 22),
          );
      expect(errors, isEmpty);
    });

    test('身份证号、邮箱与生日都留空时同样通过', () {
      final Map<PersonnelField, String> errors =
          PersonnelValidation.validateForm(
            name: '张三',
            idCard: '',
            email: '',
            birthday: null,
            position: PositionName.staff,
            phone: '',
          );
      expect(errors, isEmpty);
    });
  });
}
