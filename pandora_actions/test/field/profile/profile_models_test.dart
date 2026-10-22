import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';

import 'profile_test_doubles.dart';

void main() {
  group('业务时钟：东八区自然月窗口', () {
    test('UTC+8 跨日边界决定月份（UTC 15:59:59 仍是上月最后一天）', () {
      final ProfileClock beforeMidnight = ProfileClock(
        fixedNow: DateTime.utc(2026, 1, 31, 15, 59, 59),
      );
      final ProfileClock afterMidnight = ProfileClock(
        fixedNow: DateTime.utc(2026, 1, 31, 16),
      );

      expect(beforeMidnight.currentMonth(), const ProfileMonth(2026, 1));
      expect(afterMidnight.currentMonth(), const ProfileMonth(2026, 2));
    });

    test('业务日期按固定偏移换算，不使用本机时区', () {
      const ProfileClock clock = ProfileClock();
      final DateTime date = clock.businessDateOf(DateTime.utc(2026, 2, 1, 3));

      expect(<int>[date.year, date.month, date.day], <int>[2026, 2, 1]);
    });

    test('nowProvider 优先于 fixedNow，可模拟跨月', () {
      DateTime now = DateTime.utc(2026, 1, 15);
      final ProfileClock clock = ProfileClock(
        fixedNow: DateTime.utc(1999, 1, 1),
        nowProvider: () => now,
      );

      expect(clock.currentMonth(), const ProfileMonth(2026, 1));
      now = DateTime.utc(2026, 2, 3);
      expect(clock.currentMonth(), const ProfileMonth(2026, 2));
    });
  });

  group('ProfileMonth', () {
    test('当月天数按真实日历（含闰年）', () {
      expect(const ProfileMonth(2026, 2).daysInMonth, 28);
      expect(const ProfileMonth(2024, 2).daysInMonth, 29);
      expect(const ProfileMonth(2026, 4).daysInMonth, 30);
      expect(const ProfileMonth(2026, 12).daysInMonth, 31);
    });

    test('越界日期不属于本月', () {
      const ProfileMonth february = ProfileMonth(2026, 2);

      expect(february.containsDay(0), isFalse);
      expect(february.containsDay(1), isTrue);
      expect(february.containsDay(28), isTrue);
      expect(february.containsDay(29), isFalse);
      expect(february.containsDay(32), isFalse);
    });

    test('标签与查询指纹稳定', () {
      const ProfileMonth january = ProfileMonth(2026, 1);

      expect(january.label, '2026.01');
      expect(january.queryKey, 'profile-stats:2026-01');
      expect(january, const ProfileMonth(2026, 1));
      expect(january.hashCode, const ProfileMonth(2026, 1).hashCode);
      expect(january == const ProfileMonth(2026, 2), isFalse);
      expect(
        const ProfileMonth(2026, 1).compareTo(const ProfileMonth(2026, 2)),
        lessThan(0),
      );
    });
  });

  group('ProfileMonthlyStats：活跃度二值与工作量去重', () {
    const ProfileMonth february = ProfileMonth(2026, 2);

    test('有日志记 1、无日志记 0；同一天重复只算一次', () {
      final ProfileMonthlyStats stats = ProfileMonthlyStats.of(
        month: february,
        savedDays: <int>[3, 3, 5],
      );

      expect(stats.hasLogOn(3), isTrue);
      expect(stats.hasLogOn(5), isTrue);
      expect(stats.hasLogOn(4), isFalse);
      expect(stats.activeDayCount, 2);
    });

    test('越界日期被丢弃，不进入热图', () {
      final ProfileMonthlyStats stats = ProfileMonthlyStats.of(
        month: february,
        savedDays: <int>[0, 1, 28, 29, 32, -3],
      );

      expect(stats.savedDays, <int>{1, 28});
    });

    test('工作量按不同任务去重，空任务 id 不计', () {
      final ProfileMonthlyStats stats = ProfileMonthlyStats.of(
        month: february,
        referencedTaskIds: <String>['t-1', 't-2', 't-1', '  ', '', ' t-2 '],
      );

      expect(stats.workloadTaskCount, 2);
      expect(stats.referencedTaskIds, <String>{'t-1', 't-2'});
    });

    test('无日志无引用是真实零值，不是失败或空态', () {
      final ProfileMonthlyStats stats = ProfileMonthlyStats.of(month: february);

      expect(stats.isZero, isTrue);
      expect(stats.activeDayCount, 0);
      expect(stats.workloadTaskCount, 0);
    });
  });

  group('ProfileUser', () {
    test('头像标识取姓名首个字素；姓名缺失时不伪造', () {
      expect(userZhang(name: '张三').avatarInitial, '张');
      expect(userZhang(name: '欧阳锋').avatarInitial, '欧');
      expect(userZhang(name: '   ').avatarInitial, '?');
      expect(userZhang(name: '').avatarInitial, '?');
    });

    test('职位缺失时如实说明', () {
      expect(userZhang(positionName: '团队长').positionLabel, '团队长');
      expect(userZhang(positionName: null).positionLabel, '职位未记录');
      expect(userZhang(positionName: '  ').hasPosition, isFalse);
    });

    test('toDraft 只带本人可写字段：姓名与身份证号不进草稿', () {
      final ProfileDraft draft = userZhang().toDraft();

      expect(draft.email, 'zhangsan@example.com');
      expect(draft.birthday, DateTime(1990, 1, 1));
      expect(draft.phone, '+86 138-0000-0000');
      expect(draft.mbti, 'INTJ');
      expect(draft.toString(), isNot(contains('张三')));
      expect(draft.toString(), isNot(contains('110101199001011234')));
    });

    test('字段闭集不含职称、姓名与身份证号（身份字段只读）', () {
      // 结构性守卫：一旦有人把身份字段加回可写集合，这条会失败。
      expect(ProfileField.values, <ProfileField>[
        ProfileField.email,
        ProfileField.birthday,
        ProfileField.phone,
        ProfileField.mbti,
      ]);
    });
  });

  group('ProfileDraft 表单校验（与服务端同口径）', () {
    test('邮箱可留空；非空时须符合单个 @ 的地址形状', () {
      expect(const ProfileDraft().isValid, isTrue);
      expect(const ProfileDraft(email: '   ').isValid, isTrue);
      expect(const ProfileDraft(email: 'name@example.com').isValid, isTrue);
      expect(
        const ProfileDraft(
          email: 'first.last+tag@sub.example.cn',
        ).isValid,
        isTrue,
      );

      expect(
        const ProfileDraft(email: 'abc@def').validate()[ProfileField.email],
        '邮箱请填写如 name@example.com 的地址',
      );
      for (final String invalid in <String>[
        'abc@def.c',
        'abc@@example.com',
        'abc example.com',
        ' @example.com',
      ]) {
        expect(
          ProfileDraft(email: invalid).isValid,
          isFalse,
          reason: '$invalid 应被拒绝',
        );
      }

      final String exactly128 = '${'a' * 116}@example.com';
      expect(exactly128.length, 128);
      expect(ProfileDraft(email: exactly128).isValid, isTrue);
      expect(ProfileDraft(email: 'a$exactly128').isValid, isFalse);
    });

    test('生日可留空；非空时不得晚于今天，也不得早于 1900-01-01', () {
      final DateTime today = DateTime(2026, 10, 22);

      expect(const ProfileDraft().isValid, isTrue);
      expect(ProfileDraft(birthday: today).validate(today: today), isEmpty);
      expect(
        ProfileDraft(
          birthday: DateTime(1990, 1, 1),
        ).validate(today: today),
        isEmpty,
      );
      expect(
        ProfileDraft(
          birthday: DateTime(2026, 10, 23),
        ).validate(today: today)[ProfileField.birthday],
        '生日不能晚于今天',
      );
      expect(
        ProfileDraft(
          birthday: DateTime(1899, 12, 31),
        ).validate(today: today)[ProfileField.birthday],
        '生日不能早于 1900-01-01',
      );
      expect(
        ProfileDraft(
          birthday: DateTime(1900, 1, 1),
        ).validate(today: today),
        isEmpty,
      );
    });

    test('电话可留空，trim 后最多 32 个代码点并拒绝控制字符', () {
      expect(const ProfileDraft(phone: '010-12345678').isValid, isTrue);
      expect(const ProfileDraft(phone: '+86 138-0000-0000').isValid, isTrue);
      expect(const ProfileDraft(phone: '138 0013 8000 转 123').isValid, isTrue);
      expect(const ProfileDraft(phone: '').isValid, isTrue);
      expect(ProfileDraft(phone: '1' * 32).isValid, isTrue);
      expect(ProfileDraft(phone: ' ${'1' * 32} ').isValid, isTrue);
      expect(
        ProfileDraft(phone: '1' * 33).validate()[ProfileField.phone],
        '电话号码最多 32 个字符',
      );
      expect(ProfileDraft(phone: '😀' * 32).isValid, isTrue);
      expect(ProfileDraft(phone: '😀' * 33).isValid, isFalse);

      for (final String control in <String>[
        '010\u0000123',
        '010\u007f123',
        '010\u009f123',
      ]) {
        expect(
          ProfileDraft(phone: control).validate()[ProfileField.phone],
          '电话号码不能包含控制字符',
          reason: control,
        );
      }
    });

    test('MBTI 必须是真实 16 型之一（拒绝 IIII 这类不存在的组合）', () {
      expect(const ProfileDraft(mbti: 'intj').isValid, isTrue);
      expect(const ProfileDraft(mbti: 'intj').normalizedMbti, 'INTJ');
      for (final String type in ProfileMbti.types) {
        expect(
          ProfileDraft(mbti: type.toLowerCase()).isValid,
          isTrue,
          reason: '$type 应被接受',
        );
      }
      expect(ProfileMbti.types.length, 16);
      expect(
        const ProfileDraft(mbti: 'IIII').validate()[ProfileField.mbti],
        'MBTI 请填写 16 型之一，如 INTJ',
      );
      expect(const ProfileDraft(mbti: 'XXXX').validate()[ProfileField.mbti], isNotNull);
      expect(const ProfileDraft(mbti: 'INT').validate()[ProfileField.mbti], isNotNull);
      expect(const ProfileDraft(mbti: 'INTX').validate()[ProfileField.mbti], isNotNull);
      // Q-97 已确认：MBTI 可空，非空时才要求 16 型。
      expect(const ProfileDraft(mbti: '').isValid, isTrue);
    });
  });

  group('ProfilePasswordDraft 表单校验（Q-97 已确认口令边界）', () {
    test('当前密码非空；新密码至少 8 个字符（后端 String.length 口径）', () {
      expect(
        const ProfilePasswordDraft()
            .validate()[ProfilePasswordField.currentPassword],
        '请输入当前密码',
      );
      expect(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '        ',
          confirmPassword: '        ',
        ).validate()[ProfilePasswordField.newPassword],
        '请输入新密码',
      );
      expect(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '1234567',
          confirmPassword: '1234567',
        ).validate()[ProfilePasswordField.newPassword],
        '新密码至少 8 个字符',
      );
      expect(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '12345678',
          confirmPassword: '12345678',
        ).isValid,
        isTrue,
      );
      // 后端按 Java String.length（UTF-16 单元）：4 个 emoji = 8 个单元，可接受；
      // 3 个 emoji = 6 个单元，不足。7 个 ASCII 字符同样不足（上方用例）。
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '😀' * 4,
          confirmPassword: '😀' * 4,
        ).isValid,
        isTrue,
      );
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '😀' * 3,
          confirmPassword: '😀' * 3,
        ).isValid,
        isFalse,
      );
      // 不追加「不得与当前相同」的未确认限制。
      expect(
        const ProfilePasswordDraft(
          currentPassword: 'same-pass-1',
          newPassword: 'same-pass-1',
          confirmPassword: 'same-pass-1',
        ).isValid,
        isTrue,
      );
      expect(
        const ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'new-pass-1',
          confirmPassword: 'new-pass-2',
        ).validate()[ProfilePasswordField.confirmPassword],
        '两次输入的新密码不一致',
      );
    });

    test('新密码按 UTF-8 不超过 72 字节', () {
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'a' * 72,
          confirmPassword: 'a' * 72,
        ).isValid,
        isTrue,
      );
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: 'a' * 73,
          confirmPassword: 'a' * 73,
        ).validate()[ProfilePasswordField.newPassword],
        '新密码不能超过 72 字节',
      );
      // 中文 3 字节：24 字 = 72 字节，25 字 = 75 字节。
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '中' * 24,
          confirmPassword: '中' * 24,
        ).isValid,
        isTrue,
      );
      expect(
        ProfilePasswordDraft(
          currentPassword: 'old-pass-1',
          newPassword: '中' * 25,
          confirmPassword: '中' * 25,
        ).isValid,
        isFalse,
      );
    });

    test('改密草稿与请求形状都不回显密码内容', () {
      const ProfilePasswordDraft draft = ProfilePasswordDraft(
        currentPassword: 'old-pass-1',
        newPassword: 'new-pass-1',
        confirmPassword: 'new-pass-1',
      );
      const ProfilePasswordChange change = ProfilePasswordChange(
        currentPassword: 'old-pass-1',
        newPassword: 'new-pass-1',
      );

      expect(draft.toString(), isNot(contains('old-pass-1')));
      expect(draft.toString(), isNot(contains('new-pass-1')));
      expect(change.toString(), isNot(contains('old-pass-1')));
      expect(change.toString(), isNot(contains('new-pass-1')));
    });
  });

  group('失败类型与文字', () {
    test('稳定 code 只映射 backend--user 已定义的失败族', () {
      expect(ProfileFailureKind.unauthenticated.backendCode, 'UNAUTHENTICATED');
      expect(ProfileFailureKind.forbidden.backendCode, 'FORBIDDEN');
      expect(ProfileFailureKind.notFound.backendCode, 'NOT_FOUND');
      expect(ProfileFailureKind.validation.backendCode, 'VALIDATION_FAILED');
      expect(ProfileFailureKind.conflict.backendCode, 'STATE_CONFLICT');
      expect(ProfileFailureKind.rateLimited.backendCode, 'RATE_LIMITED');
      expect(ProfileFailureKind.server.backendCode, 'INTERNAL_ERROR');
      expect(ProfileFailureKind.network.backendCode, isNull);
      expect(ProfileFailureKind.unknown.backendCode, isNull);
    });

    test('数据源不可用时只给普通用户文案，不回显契约/异常/诊断细节', () {
      const BackendUnavailable error = BackendUnavailable(
        '读取本人资料',
        detail: '业务数据端口未接入（具体 API 绑定按 Q-96 后置）',
      );
      final String message = describeProfileError(error);

      expect(message, '读取本人资料暂不可用，请稍后重试');
      for (final String leak in <String>[
        'OpenAPI',
        '契约',
        '端口',
        '后端',
        '服务端',
        '未连接',
        '推测',
        'Q-96',
        'Exception',
        'BackendUnavailable',
      ]) {
        expect(message, isNot(contains(leak)), reason: '界面文案不应出现「$leak」');
      }
      // 诊断信息仍可被日志/排查读取，只是不呈现。
      expect(error.detail, contains('Q-96'));
      expect(error.toString(), contains('读取本人资料'));
    });

    test('读取/保存/改密/退出都有普通用户能理解的暂不可用文案', () {
      const List<String> operations = <String>[
        '读取本人资料',
        '保存本人资料',
        '修改本人密码',
        '读取当月活跃度与工作量',
        '退出登录',
        '完成退出',
      ];
      for (final String operation in operations) {
        final String message = describeProfileError(
          BackendUnavailable(operation, detail: '诊断 detail 不应出现'),
        );
        expect(message, '$operation暂不可用，请稍后重试');
        expect(message, isNot(contains('诊断')));
      }
    });

    test('失败文字不含异常类名、堆栈或实现细节', () {
      final String repository = describeProfileError(
        const UnavailableProfileRepository(),
      );
      final String session = describeProfileError(
        const UnavailableProfileSession(),
      );
      final String failure = describeProfileError(
        const ProfileFailure(ProfileFailureKind.unknown),
      );

      expect(repository, '操作失败，请重试');
      expect(session, '操作失败，请重试');
      expect(failure, '操作失败，请重试');
      for (final String text in <String>[repository, session, failure]) {
        expect(text, isNot(contains('Exception')));
        expect(text, isNot(contains('UnavailableProfile')));
        expect(text, isNot(contains('ProfileFailure')));
      }
    });

    test('服务端失败族只有普通说明，且不把失败说成空数据', () {
      const Map<ProfileFailureKind, String> expected =
          <ProfileFailureKind, String>{
            ProfileFailureKind.unauthenticated: '当前登录状态已失效，请重新登录',
            ProfileFailureKind.forbidden: '没有访问权限',
            ProfileFailureKind.notFound: '目标记录不存在',
            ProfileFailureKind.validation: '填写内容不符合要求，请检查后重试',
            ProfileFailureKind.conflict: '当前状态不允许该操作，请刷新后重试',
            ProfileFailureKind.rateLimited: '操作过于频繁，请稍后重试',
            ProfileFailureKind.network: '网络不可用，请检查网络后重试',
            ProfileFailureKind.server: '暂时无法完成，请稍后重试',
            ProfileFailureKind.unknown: '操作失败，请重试',
          };
      for (final MapEntry<ProfileFailureKind, String> entry
          in expected.entries) {
        final String text = describeProfileError(ProfileFailure(entry.key));
        expect(text, entry.value);
        expect(text, isNot(contains('暂无数据')));
        expect(text, isNot(contains('0')));
      }
    });

    test('字段级错误只映射已知应用层字段名', () {
      final Map<ProfileField, String> profile = profileFieldErrors(
        <String, String>{'email': ' 邮箱不符合要求 ', 'phone': '', 'title': '职称不合法'},
      );
      final Map<ProfilePasswordField, String> password = passwordFieldErrors(
        <String, String>{'currentPassword': '当前密码不正确', 'unknown': 'x'},
      );

      expect(profile, <ProfileField, String>{ProfileField.email: '邮箱不符合要求'});
      expect(password, <ProfilePasswordField, String>{
        ProfilePasswordField.currentPassword: '当前密码不正确',
      });
    });

    test('带 message 的业务失败原样呈现', () {
      expect(
        describeProfileError(
          const ProfileFailure(
            ProfileFailureKind.unauthenticated,
            message: '当前密码不正确',
          ),
        ),
        '当前密码不正确',
      );
      expect(
        describeProfileError(
          const ProfileFailure(ProfileFailureKind.forbidden),
        ),
        '没有访问权限',
      );
      expect(describeProfileError('unexpected'), '操作失败，请重试');
    });
  });
}
