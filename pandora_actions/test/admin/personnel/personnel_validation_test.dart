import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_validation.dart';

/// 校验口径：姓名 trim 后 1..32 个 Unicode 代码点且只允许姓名可用字符；
/// 身份证号必填、18 位、日期有效且 GB 11643 校验位正确；电话可空、trim 后
/// 11 位中国大陆手机号；邮箱可空、非空时单个 `@` 的地址形状；生日只从证件号推导；
/// MBTI 保持真实 16 型。
void main() {
  group('身份证与字段错误', () {
    group('姓名', () {
      test('必填：trim 后为空被拒绝', () {
        expect(PersonnelValidation.validateName(''), isNotNull);
        expect(PersonnelValidation.validateName('   '), isNotNull);
        expect(PersonnelValidation.validateName('张三'), isNull);
      });

      test('只允许汉字与间隔号', () {
        for (final String valid in <String>[
          '张三',
          '阿卜杜拉·买买提',
          '欧阳·娜娜',
          '李㐀',
          '王龘',
        ]) {
          expect(
            PersonnelValidation.validateName(valid),
            isNull,
            reason: '$valid 应通过',
          );
        }
      });

      test('拒绝字母、数字、空格、连字符、撇号、emoji、换行与控制字符', () {
        for (final String invalid in <String>[
          'Anne-Marie',
          "O'Neil",
          '李 四',
          'Élodie Durand',
          '张3',
          '张A',
          '张😀',
          '张\n三',
          '张\t三',
          '张\u0000三',
          '\n张三',
          '张三\r\n',
          '\t张三',
          '张三\u0085',
          '张@三',
        ]) {
          expect(
            PersonnelValidation.validateName(invalid),
            isNotNull,
            reason: '$invalid 应被拒绝',
          );
        }
      });

      test('trim 后最多 32 个 Unicode 代码点', () {
        final String exactly32 = List<String>.filled(32, '张').join();
        final String tooLong33 = List<String>.filled(33, '张').join();

        expect(PersonnelValidation.validateName('  $exactly32  '), isNull);
        expect(PersonnelValidation.validateName(tooLong33), isNotNull);
        expect(PersonnelValidation.normalizeName('  $exactly32  '), exactly32);
      });
    });

    group('身份证号', () {
      test('必填', () {
        expect(PersonnelValidation.validateIdCard(''), isNotNull);
        expect(PersonnelValidation.validateIdCard('   '), isNotNull);
        expect(PersonnelValidation.normalizeIdCard('  '), isEmpty);
      });

      test('18 位、日期有效且 GB 11643 校验位正确', () {
        expect(
          PersonnelValidation.validateIdCard('110101199001011237'),
          isNull,
        );
        expect(
          PersonnelValidation.validateIdCard('11010519491231002X'),
          isNull,
        );
        for (final String invalid in <String>[
          '11010119900101123', // 17 位
          '1101011990010112345', // 19 位
          '11010119900101123Y', // 末位非 X
          '11010119900101 237', // 中间空格
          '11010119900101123４', // 全角数字
          '110101199001011234', // 校验位错误
          '110101199002301237', // 2 月 30 日不存在
          '110101209901011237', // 出生日期在未来
        ]) {
          expect(
            PersonnelValidation.validateIdCard(
              invalid,
              today: DateTime(2026, 10, 22),
            ),
            isNotNull,
            reason: '$invalid 应被拒绝',
          );
        }
      });

      test('末位小写 x 归一为大写 X 后合法', () {
        expect(
          PersonnelValidation.validateIdCard(
            '11010519491231002x',
            today: DateTime(2026, 10, 22),
          ),
          isNull,
        );
        expect(
          PersonnelValidation.normalizeIdCard(' 11010519491231002x '),
          '11010519491231002X',
        );
      });

      test('生日只从合法身份证号推导', () {
        expect(
          PersonnelValidation.birthdayFromIdCard(
            '110101199001011237',
            today: DateTime(2026, 10, 22),
          ),
          DateTime(1990, 1, 1),
        );
        expect(
          PersonnelValidation.birthdayFromIdCard(
            '110101199001011234',
            today: DateTime(2026, 10, 22),
          ),
          isNull,
          reason: '校验位错误不能推导生日',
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

    group('职位', () {
      test('必填且取五值之一', () {
        expect(PersonnelValidation.validatePosition(null), isNotNull);
        for (final PositionName position in PositionName.values) {
          expect(PersonnelValidation.validatePosition(position), isNull);
        }
      });
    });

    group('中国大陆手机号', () {
      test('可留空或仅含空白', () {
        for (final value in ['', '   ']) {
          expect(PersonnelValidation.validatePhone(value), isNull);
        }
      });

      test('合法号段与首尾空白', () {
        for (final value in ['13800138000', '19912345678', ' 13900139000 ']) {
          expect(PersonnelValidation.validatePhone(value), isNull);
        }
      });

      test('拒绝不完整、超长、非法号段及非 ASCII 数字', () {
        for (final value in [
          '1380013800',
          '138001380000',
          '12800138000',
          '23800138000',
          '+8613800138000',
          '138 0013 8000',
          '１３８００１３８０００',
          '1380013800a',
          '138\n00138000',
        ]) {
          expect(
            PersonnelValidation.validatePhone(value),
            isNotNull,
            reason: value,
          );
        }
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
      test('姓名、身份证号、邮箱与电话边界错误汇总到对应字段', () {
        final Map<PersonnelField, String> errors =
            PersonnelValidation.validateForm(
              name: List<String>.filled(33, '张').join(),
              idCard: '110101199001011234',
              email: 'abc@def',
              position: PositionName.staff,
              phone: List<String>.filled(33, '1').join(),
              today: DateTime(2026, 10, 22),
            );

        expect(errors.keys, contains(PersonnelField.name));
        expect(errors.keys, contains(PersonnelField.idCard));
        expect(errors.keys, contains(PersonnelField.email));
        expect(errors.keys, contains(PersonnelField.phone));
        expect(errors.containsKey(PersonnelField.birthday), isFalse);
      });

      test('字段边界值可共同通过', () {
        final Map<PersonnelField, String> errors =
            PersonnelValidation.validateForm(
              name: List<String>.filled(32, '张').join(),
              idCard: '110101199001011237',
              email: '',
              position: PositionName.staff,
              phone: '13800138000',
              mbti: MbtiType.intj,
              today: DateTime(2026, 10, 22),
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
        expect(errors.containsKey(PersonnelField.birthday), isFalse);
      });

      test('姓名 + 职位 + 合法身份证号时通过', () {
        final Map<PersonnelField, String> errors =
            PersonnelValidation.validateForm(
              name: '张三',
              idCard: '11010519491231002X',
              email: 'zhangsan@example.com',
              position: PositionName.staff,
              phone: '',
              mbti: MbtiType.intj,
              today: DateTime(2026, 10, 22),
            );
        expect(errors, isEmpty);
      });

      test('邮箱留空但身份证号仍必填', () {
        final Map<PersonnelField, String> errors =
            PersonnelValidation.validateForm(
              name: '张三',
              idCard: '',
              email: '',
              position: PositionName.staff,
              phone: '',
            );
        expect(errors.keys, <PersonnelField>[PersonnelField.idCard]);
      });

      test('编辑原空身份证可留空，主动填写非法仍拒绝', () {
        final Map<PersonnelField, String> emptyAllowed =
            PersonnelValidation.validateForm(
              name: '管理员',
              idCard: '   ',
              email: '',
              position: PositionName.admin,
              phone: '',
              allowEmptyIdCard: true,
            );
        expect(emptyAllowed, isEmpty);

        final Map<PersonnelField, String> invalidFilled =
            PersonnelValidation.validateForm(
              name: '管理员',
              idCard: 'x',
              email: '',
              position: PositionName.admin,
              phone: '',
              allowEmptyIdCard: true,
            );
        expect(invalidFilled.keys, <PersonnelField>[PersonnelField.idCard]);
      });
    });
  });
}
