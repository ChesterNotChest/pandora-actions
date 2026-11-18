import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/field/features/journal/api/journal_content_codec.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/profile/api/profile_api_repository.dart';
import 'package:pandora_actions/field/features/profile/profile_models.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';

import 'support.dart';

Map<String, Object?> detailJson({
  String realName = '张三',
  String? idCard = '110101199001011234',
  String? email = 'zhangsan@example.com',
  String? birthday = '1990-01-01',
  String? phone = '13800000000',
  String? mbti = 'INTJ',
  int employmentDays = 88,
}) => <String, Object?>{
  'userId': 42,
  'username': 'me',
  'realName': realName,
  'idCard': idCard,
  'email': email,
  'birthday': birthday,
  'position': '部门老总',
  'phone': phone,
  'mbti': mbti,
  'status': 'ENABLED',
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-10-01T00:00:00.000Z',
  // 后端派生的在职天数：客户端只消费，不自行换算。
  'employmentDays': employmentDays,
  'employmentDuration': '0年2月28天',
};

void main() {
  test('profile 本人资料读取/字段修改/改密/当月统计来自真实响应', () async {
    final String dayOne = JournalContentCodec.encode(
      const JournalDraft(
        body: '一天的日志正文',
        references: <JournalTaskRef>[JournalTaskRef(taskId: '7', title: '任务七')],
      ),
    );
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      if (request.url.path == '/api/profile' && request.method == 'GET') {
        return jsonResponse(detailJson());
      }
      if (request.url.path == '/api/profile' && request.method == 'PUT') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        // 姓名、身份证号与生日不在本人改资料形状里：请求不得带它们。
        expect(body.containsKey('realName'), isFalse);
        expect(body.containsKey('idCard'), isFalse);
        expect(body.containsKey('birthday'), isFalse);
        expect(body['email'], 'lisi@example.com');
        expect(body['phone'], '13900000000');
        expect(body['mbti'], 'ENFP');
        return jsonResponse(
          detailJson(
            email: 'lisi@example.com',
            birthday: '1991-02-03',
            phone: '13900000000',
            mbti: 'ENFP',
          ),
        );
      }
      if (request.url.path == '/api/profile/password') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['currentPassword'], 'old-pass');
        expect(body['newPassword'], 'new-pass');
        return jsonResponse(null);
      }
      if (request.url.path == '/api/tasks/assigned/candidates') {
        // 工作量与 AI 同口径：只读本人有效关联任务，按截止月份与 CLOSED
        // 状态在客户端统计；日志是否引用任务不影响该结果。
        expect(request.url.queryParameters['page'], '0');
        expect(request.url.queryParameters['size'], '100');
        expect(request.url.queryParameters.containsKey('creatorId'), isFalse);
        expect(request.url.queryParameters.containsKey('userId'), isFalse);
        expect(request.url.queryParameters.containsKey('month'), isFalse);
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 8,
              'name': '十月截止的已完成任务',
              'status': 'CLOSED',
              'startTime': '2026-10-01T00:00:00.000Z',
              'endTime': '2026-10-15T00:00:00.000Z',
            },
            <String, Object?>{
              'id': 9,
              'name': '十月截止的进行中任务',
              'status': 'IN_PROGRESS',
              'startTime': '2026-10-01T00:00:00.000Z',
              'endTime': '2026-10-16T00:00:00.000Z',
            },
            <String, Object?>{
              'id': 10,
              'name': '九月截止的已完成任务',
              'status': 'CLOSED',
              'startTime': '2026-09-01T00:00:00.000Z',
              'endTime': '2026-09-15T00:00:00.000Z',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 3,
          'last': true,
        });
      }
      if (request.url.path == '/api/journals') {
        expect(request.url.queryParameters['creatorId'], '42');
        expect(request.url.queryParameters['start'], '2026-10-01');
        expect(request.url.queryParameters['end'], '2026-10-31');
        return jsonResponse(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'id': 71,
              'content': dayOne,
              'creatorId': 42,
              'date': '2026-10-02',
            },
            <String, Object?>{
              'id': 72,
              'content': '普通原文',
              'creatorId': 42,
              'date': '2026-10-05',
            },
          ],
          'page': 0,
          'size': 100,
          'total': 2,
          'last': true,
        });
      }
      return errorResponse(404, code: 'NOT_FOUND', message: 'unexpected');
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final ProfileApiRepository repository = ProfileApiRepository(api);

    final ProfileUser user = await repository.readOwnProfile();
    expect(user.id, '42');
    expect(user.name, '张三');
    expect(user.positionName, '部门老总');

    final ProfileUser updated = await repository.updateOwnProfile(
      const ProfileDraft(
        email: ' lisi@example.com ',
        phone: ' 13900000000 ',
        mbti: 'enfp',
      ),
    );
    expect(updated.email, 'lisi@example.com');
    expect(updated.mbti, 'ENFP');
    // 在职天数只消费后端派生值。
    expect(updated.employmentDays, 88);
    expect(updated.employmentDaysLabel, '0年2月28天');
    // 本人请求不带生日：服务端保留原值，客户端只消费返回。
    final http.Request put = harness.requests.firstWhere(
      (http.Request r) => r.method == 'PUT' && r.url.path == '/api/profile',
    );
    expect(put.body, isNot(contains('birthday')));

    await repository.changeOwnPassword(
      const ProfilePasswordChange(
        currentPassword: 'old-pass',
        newPassword: 'new-pass',
      ),
    );

    final ProfileMonthlyStats stats = await repository.readMonthlyStats(
      const ProfileMonth(2026, 10),
    );
    expect(stats.activeDayCount, 2);
    expect(stats.savedDays, <int>{2, 5});
    // 日志里的任务引用不参与工作量；只统计本月截止的本人已完成任务。
    expect(stats.workloadTaskCount, 1);
    expect(stats.referencedTaskIds, <String>{'8'});
    expect(stats.workloadAvailable, isTrue);

    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('profile 留空电话/邮箱/MBTI 提交空串清除，生日不在请求形状内', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness((
      http.Request request,
    ) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/profile');
      final Map<String, dynamic> body =
          jsonDecode(request.body) as Map<String, dynamic>;
      expect(body.containsKey('realName'), isFalse);
      expect(body.containsKey('idCard'), isFalse);
      expect(body.containsKey('birthday'), isFalse, reason: '生日已退出本人可写形状');
      expect(body['email'], '', reason: '邮箱清空必须发空串；null 会被后端当成保留');
      expect(body['phone'], '', reason: '电话清空必须发空串；null 会被后端当成保留');
      expect(body['mbti'], '', reason: 'MBTI 清空必须发空串；null 会被后端当成保留');
      return jsonResponse(
        detailJson(
          email: null,
          birthday: '1990-01-01',
          phone: null,
          mbti: null,
        ),
      );
    });
    final api = await harness.build();
    addTearDown(harness.dispose);
    final ProfileApiRepository repository = ProfileApiRepository(api);

    final ProfileUser updated = await repository.updateOwnProfile(
      const ProfileDraft(email: '', phone: '', mbti: ''),
    );

    expect(updated.birthday, DateTime(1990, 1, 1), reason: '服务端保留了原生日');
    expect(updated.email, isNull);
    expect(updated.phone, isNull);
    expect(updated.mbti, isNull);
    expect(harness.requests.length, 1, reason: '清空不应被旧防卫挡下，也不应额外读取一次资料');
  });

  test('profile 服务端字段错误映射到应用层字段，不丢掉邮箱/电话/MBTI', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async => errorResponse(
        400,
        code: 'VALIDATION_FAILED',
        message: '请求参数校验失败',
        fields: <String, String>{
          'email': '邮箱格式不正确',
          'birthday': '生日取值非法',
          'phone': '电话号码过长',
          'mbti': 'MBTI 需为十六型之一',
        },
      ),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final ProfileApiRepository repository = ProfileApiRepository(api);

    await expectLater(
      repository.updateOwnProfile(
        const ProfileDraft(email: 'bad@', phone: '13800000000', mbti: 'INTJ'),
      ),
      throwsA(
        isA<ProfileFailure>()
            .having(
              (ProfileFailure f) => f.fieldErrors.keys,
              'fieldErrors keys',
              containsAll(<String>['email', 'phone', 'mbti']),
            )
            .having(
              (ProfileFailure f) => f.fieldErrors['email'],
              'email error',
              '邮箱格式不正确',
            ),
      ),
    );
  });

  test('profile 重置密码错误映射为领域失败，不把 401 当成功', () async {
    final FieldApiTestHarness harness = FieldApiTestHarness(
      (http.Request request) async =>
          errorResponse(401, code: 'UNAUTHENTICATED', message: '当前密码不正确'),
    );
    final api = await harness.build();
    addTearDown(harness.dispose);
    final ProfileApiRepository repository = ProfileApiRepository(api);

    await expectLater(
      repository.changeOwnPassword(
        const ProfilePasswordChange(
          currentPassword: 'bad',
          newPassword: 'new-pass',
        ),
      ),
      throwsA(
        isA<ProfileFailure>().having(
          (ProfileFailure f) => f.kind,
          'kind',
          ProfileFailureKind.unauthenticated,
        ),
      ),
    );
  });
}
