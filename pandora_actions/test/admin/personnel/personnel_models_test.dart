import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';

// 该测试替身文件同时提供 adminViewer / headViewer / unknownViewer 三个操作者事实。
import 'support/fake_personnel_repository.dart';

void main() {
  group('PositionName —— backend--user 的五值闭集与层级', () {
    test('取值集合为管理员、创始人、部门老总、团队长、员工', () {
      expect(
        PositionName.values.map((PositionName p) => p.label).toList(),
        <String>['管理员', '创始人', '部门老总', '团队长', '员工'],
      );
    });

    test('层级：管理员 = 创始人 > 部门老总 > 团队长 > 员工', () {
      expect(PositionName.admin.rank, PositionName.founder.rank);
      expect(
        PositionName.admin.rank,
        greaterThan(PositionName.departmentHead.rank),
      );
      expect(
        PositionName.departmentHead.rank,
        greaterThan(PositionName.teamLead.rank),
      );
      expect(PositionName.teamLead.rank, greaterThan(PositionName.staff.rank));
    });

    test('管理员与创始人是两个独立取值，不合并', () {
      expect(PositionName.admin, isNot(PositionName.founder));
      expect(PositionName.admin.isAdmin, isTrue);
      expect(PositionName.founder.isAdmin, isFalse);
    });

    test('解析已有字面量与中文名', () {
      expect(PositionName.tryParse('admin'), PositionName.admin);
      expect(PositionName.tryParse('管理员'), PositionName.admin);
      expect(
        PositionName.tryParse('departmentHead'),
        PositionName.departmentHead,
      );
      expect(PositionName.tryParse('部门老总'), PositionName.departmentHead);
      expect(PositionName.tryParse('队长'), PositionName.teamLead);
    });

    test('未识别取值返回 null，不猜测、不落到默认职位', () {
      expect(PositionName.tryParse('超管'), isNull);
      expect(PositionName.tryParse(''), isNull);
      expect(PositionName.tryParse(null), isNull);
    });
  });

  group('PersonnelStatus —— 离职以 DISABLED 表达', () {
    test('DISABLED 解析为已离职', () {
      expect(PersonnelStatus.tryParse('DISABLED'), PersonnelStatus.disabled);
      expect(PersonnelStatus.tryParse('disabled'), PersonnelStatus.disabled);
      expect(PersonnelStatus.disabled.label, '已离职');
    });

    test('在职取值可解析', () {
      expect(PersonnelStatus.tryParse('ACTIVE'), PersonnelStatus.active);
      expect(PersonnelStatus.active.label, '在职');
    });

    test('未知状态返回 null，不伪装成在职', () {
      expect(PersonnelStatus.tryParse('PENDING'), isNull);
    });
  });

  group('MbtiType —— 完整 16 型，不额外限制', () {
    test('枚举即标准 16 型且互不重复', () {
      expect(MbtiType.values.length, 16);
      expect(MbtiType.values.map((MbtiType t) => t.label).toSet().length, 16);
      expect(MbtiType.values.first.label, 'ISTJ');
      expect(MbtiType.values.last.label, 'ENTJ');
    });

    test('大小写与空白宽松解析', () {
      expect(MbtiType.tryParse(' intj '), MbtiType.intj);
      expect(MbtiType.tryParse('ENFP'), MbtiType.enfp);
    });

    test('未识别写法返回 null（不截断、不猜后缀）', () {
      expect(MbtiType.tryParse('INTJ-T'), isNull);
      expect(MbtiType.tryParse('XXXX'), isNull);
      expect(MbtiType.tryParse(''), isNull);
    });
  });

  group('Personnel —— 字段事实与文本保真', () {
    test('电话号码按文本保存，保留前导零与国际区号', () {
      const Personnel person = Personnel(
        id: 'u-1',
        name: '张三',
        idCard: '11010119900101123X',
        email: 'zhangsan@example.com',
        position: PositionName.staff,
        phone: '+86 010-0001',
      );
      expect(person.phone, '+86 010-0001');
      expect(person.phone.startsWith('+86 010'), isTrue);
      expect(person.idCard, '11010119900101123X');
      expect(person.email, 'zhangsan@example.com');
    });

    test('没有职称字段；字段闭集为 id/姓名/身份证号/邮箱/生日/职位/电话/MBTI/状态', () {
      // 编译期保证：构造函数只接受这些命名参数（新增必填字段会在此暴露）。
      final Personnel person = Personnel(
        id: 'u-2',
        name: '李四',
        idCard: '110101199001011234',
        email: 'lisi@example.com',
        birthday: DateTime(1990, 1, 1),
        position: PositionName.teamLead,
        phone: '13800000000',
        mbti: MbtiType.isfj,
        status: PersonnelStatus.disabled,
      );
      expect(person.isDisabled, isTrue);
      expect(person.mbti, MbtiType.isfj);
      expect(person.birthday, DateTime(1990, 1, 1));
      // 年龄不再是字段：它是生日的派生值。
      expect(person.toString().contains('年龄'), isFalse);
    });

    test('copyWith 可清空 MBTI 而不影响其他字段', () {
      final Personnel person = Personnel(
        id: 'u-3',
        name: '王五',
        idCard: '110101199001011234',
        email: 'wangwu@example.com',
        birthday: DateTime(1985, 5, 20),
        position: PositionName.founder,
        phone: '010-9',
        mbti: MbtiType.entj,
      );
      final Personnel cleared = person.copyWith(clearMbti: true);
      expect(cleared.mbti, isNull);
      expect(cleared.name, person.name);
      expect(cleared.position, person.position);
      expect(cleared.idCard, person.idCard);
      expect(cleared.email, person.email);
      expect(cleared.birthday, person.birthday);
    });

    test('生日可未填写；copyWith 的 null 保留原值，不把生日解释为可清空', () {
      const Personnel withoutBirthday = Personnel(
        id: 'u-4',
        name: '钱七',
        position: PositionName.staff,
        phone: '',
      );
      expect(withoutBirthday.birthday, isNull);
      expect(withoutBirthday.idCard, isEmpty);
      expect(withoutBirthday.email, isEmpty);
      expect(withoutBirthday.phone, isEmpty);

      final Personnel retained = Personnel(
        id: 'u-5',
        name: '孙八',
        birthday: DateTime(1990, 1, 1),
        position: PositionName.staff,
        phone: '010-1',
      ).copyWith(birthday: null);
      expect(retained.birthday, DateTime(1990, 1, 1));
    });

    test('相等性覆盖全部字段', () {
      final Personnel a = testPerson(id: 'u-9');
      final Personnel b = testPerson(id: 'u-9');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.copyWith(status: PersonnelStatus.disabled), isNot(a));
    });
  });

  group('PersonnelDraft —— 写入形状不含密码、生日或独立日期', () {
    test('构造只接受资料字段，生日不在写入形状', () {
      final PersonnelDraft draft = PersonnelDraft(
        name: '赵六',
        idCard: '110101199001011237',
        email: 'zhaoliu@example.com',

        phone: '0000-1111',
        mbti: MbtiType.intp,
      );
      expect(draft.phone, '0000-1111');
      expect(draft.mbti, MbtiType.intp);
      expect(draft.idCard, '110101199001011237');
      expect(draft.email, 'zhaoliu@example.com');
      expect(draft.toString(), isNot(contains('生日')));
      final withContract = PersonnelDraft(
        name: draft.name,
        idCard: draft.idCard,
        email: draft.email,
        phone: draft.phone,
        mbti: draft.mbti,
        firstContract: EmployeeContractDraft.empty().copyWith(
          uploadReceipt: 'private-receipt',
        ),
      );
      expect(withContract, isNot(draft));
      expect(withContract.toString(), 'PersonnelDraft(hasFirstContract: true)');
    });
  });

  group('PersonnelQuery —— 查询条件指纹', () {
    test('关键字首尾空白不改变指纹', () {
      expect(
        const PersonnelQuery(keyword: ' 张 '),
        const PersonnelQuery(keyword: '张'),
      );
      expect(
        const PersonnelQuery(keyword: ' 张 ').hashCode,
        const PersonnelQuery(keyword: '张').hashCode,
      );
    });

    test('只裁剪首尾空白，特殊字符原样保留', () {
      const PersonnelQuery query = PersonnelQuery(keyword: '  A%_!  ');
      expect(query.normalizedKeyword, 'A%_!');
      expect(query, const PersonnelQuery(keyword: 'A%_!'));
    });

    test('状态变化改变指纹', () {
      expect(
        const PersonnelQuery(status: PersonnelStatusFilter.active),
        isNot(const PersonnelQuery(status: PersonnelStatusFilter.disabled)),
      );
    });

    test('hasFilters 反映是否带筛选', () {
      expect(const PersonnelQuery().hasFilters, isFalse);
      expect(const PersonnelQuery(keyword: '张').hasFilters, isTrue);
      expect(
        const PersonnelQuery(status: PersonnelStatusFilter.disabled).hasFilters,
        isTrue,
      );
    });

    test('状态筛选接受集合', () {
      expect(
        PersonnelStatusFilter.all.accepts(PersonnelStatus.disabled),
        isTrue,
      );
      expect(
        PersonnelStatusFilter.active.accepts(PersonnelStatus.disabled),
        isFalse,
      );
      expect(
        PersonnelStatusFilter.disabled.accepts(PersonnelStatus.disabled),
        isTrue,
      );
    });
  });

  group('PersonnelAccess —— 查看与写权限分离', () {
    test('仅管理员可以增改他人与重置他人密码', () {
      final PersonnelAccess access = PersonnelAccess.forOperator(adminViewer);
      expect(access.canView, isTrue);
      expect(access.canManageOthers, isTrue);
      expect(access.canResetOthersPassword, isTrue);
    });

    test('部门老总可查看他人但不可写、不可重置', () {
      final PersonnelAccess access = PersonnelAccess.forOperator(headViewer);
      expect(access.canView, isTrue);
      expect(access.canManageOthers, isFalse);
      expect(access.canResetOthersPassword, isFalse);
    });

    test('身份未知按只读处理', () {
      final PersonnelAccess access = PersonnelAccess.forOperator(unknownViewer);
      expect(access.canManageOthers, isFalse);
      expect(access.canResetOthersPassword, isFalse);
    });

    test('显式无权查看时不给任何写能力', () {
      expect(PersonnelAccess.denied.canView, isFalse);
      expect(PersonnelAccess.denied.canManageOthers, isFalse);
    });
  });

  group('PersonnelFailure —— 统一文案与稳定类别', () {
    test('无权限文案统一，不暴露对象存在性、数量或归属', () {
      const PersonnelFailure failure = PersonnelFailure(
        PersonnelFailureKind.forbidden,
      );
      expect(failure.userMessage, '没有执行该操作的权限。');
      expect(failure.userMessage.contains('不存在'), isFalse);
      expect(failure.userMessage.contains('已离职'), isFalse);
      expect(failure.isDenied, isTrue);
    });

    test('未认证与无权限保持可区分语义', () {
      const PersonnelFailure unauthenticated = PersonnelFailure(
        PersonnelFailureKind.unauthenticated,
      );
      const PersonnelFailure forbidden = PersonnelFailure(
        PersonnelFailureKind.forbidden,
      );
      expect(unauthenticated.kind, isNot(forbidden.kind));
      expect(unauthenticated.userMessage, isNot(forbidden.userMessage));
    });

    test('管理端准入拒绝与普通业务拒绝分开，避免误退出管理端', () {
      const PersonnelFailure admission = PersonnelFailure(
        PersonnelFailureKind.admissionDenied,
      );
      const PersonnelFailure forbidden = PersonnelFailure(
        PersonnelFailureKind.forbidden,
      );
      expect(admission.kind, isNot(forbidden.kind));
      expect(admission.isDenied, isTrue);
      expect(admission.isRetryable, isFalse);
      expect(admission.userMessage, contains('管理端登录资格'));
    });

    test('后端未连接是显式失败，不是空结果', () {
      const PersonnelFailure failure = PersonnelFailure(
        PersonnelFailureKind.backendUnavailable,
      );
      expect(failure.isUnavailable, isTrue);
      expect(failure.userMessage, contains('暂时无法访问人员数据'));
      expect(failure.isRetryable, isTrue);
    });

    test('稳定错误码到文案的映射（backend--user 失败表）', () {
      expect(
        const PersonnelFailure(PersonnelFailureKind.validationFailed)
            .userMessage,
        contains('请检查表单中标出的内容'),
      );
      expect(
        const PersonnelFailure(PersonnelFailureKind.notFound).userMessage,
        contains('不存在'),
      );
      expect(
        const PersonnelFailure(PersonnelFailureKind.stateConflict).userMessage,
        contains('刷新后重试'),
      );
      expect(
        const PersonnelFailure(PersonnelFailureKind.rateLimited).isRetryable,
        isFalse,
      );
      expect(
        const PersonnelFailure(PersonnelFailureKind.forbidden).isRetryable,
        isFalse,
      );
    });

    test('一次性凭据的字符串表示不回显密码', () {
      const OneTimeCredential credential = OneTimeCredential(
        userId: 'u-1',
        password: 'Init#2026',
      );
      expect(credential.isUsable, isTrue);
      expect(credential.toString().contains('Init#2026'), isFalse);
    });
  });
}

Personnel testPerson({String id = 'u-1'}) => Personnel(
  id: id,
  name: '测试人员',
  idCard: '110101199001011234',
  email: 'test@example.com',
  birthday: DateTime(1990, 1, 1),
  position: PositionName.staff,
  phone: '010-1',
);
