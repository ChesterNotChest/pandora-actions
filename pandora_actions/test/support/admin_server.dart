/// 管理端的假服务端：一整套「有数据」的场景，外加几个按需替换的失败场景。
///
/// 与 field_server.dart 同一套写法，数据形状同样必须与 lib/core/api/generated
/// 里的模型一一对上 —— 对不上时契约客户端不报错，只会静默地给出空值，
/// 表现出来就是「页面上什么都没有」。
///
/// 这台假服务端**不区分查询串**（假 HTTP 只拿得到 `uri.path`），故
/// `includeDisabled`、`year`、`month`、`date` 这类参数它看不见：名单一律
/// 连已离职的一起给（否则「复职」永远没对象），日历一律只给一个月的。
library;

import 'package:pandora_actions/core/session/session.dart';

import 'fake_api.dart';

/// 会话里的那个人：管理员，id = 1。
///
/// 管理端几个页面的按钮只对管理员（或创始人）露面，故覆盖用例要以这个身份
/// 进页面。id 与人员表里的第一个人是同一个 —— 「本人那一行不摆离职按钮」
/// 这条分支才有对象。
///
/// 下面这些 `xxxJson()` 一律给**裸数据**，由 [adminHandler] 用 `okJson` 包成
/// 应答体。把 `{success, data}` 抄进每个 helper 里也能写，但那样一来
/// 「包一层」的位置就有两处，稍不留神就成了 `(200, okJson(...))` 这种嵌套 ——
/// 那时 `jsonEncode` 会抛「不能编码 Record」，页面拿到的是一个连接错误。
Map<String, Object?> adminUserJson() => {
      'id': 1,
      'username': 'wangwu',
      'name': '王五',
      'position': '管理员',
      'jobTitle': '高级工程师',
      'age': 40,
      'mbti': 'ENTJ',
      'avatarUrl': null,
      'departments': ['研发部'],
      'teams': <Object>[],
    };

Map<String, Object?> _user(
  int id,
  String username,
  String name,
  String position, {
  String? jobTitle,
  int? age,
  String? mbti,
  String recordStatus = 'ACTIVE',
  List<Map<String, Object?>> departments = const [],
  List<Map<String, Object?>> teams = const [],
}) =>
    {
      'id': id,
      'username': username,
      'name': name,
      'position': position,
      'jobTitle': jobTitle,
      'age': age,
      'mbti': mbti,
      'avatarUrl': null,
      'recordStatus': recordStatus,
      'departments': departments,
      'teams': teams,
    };

/// 人员表：本人（管理员）在内三人，其中一人已离职。
///
/// 已离职的那位要在名单里，否则「复职」按钮没有对象、也就登记不上。
List<Map<String, Object?>> usersJson() => [
      _user(1, 'wangwu', '王五', '管理员',
          jobTitle: '高级工程师',
          age: 40,
          mbti: 'ENTJ',
          departments: [
            {'id': 10, 'name': '研发部'}
          ]),
      _user(3, 'lisi', '李四', '研发工程师',
          // 职称一律取自 `job-title` 的 28 格表。夹具编一个听着像的表外名称
          // （如「中级工程师」），等于替一份规格明令禁止的取值背书。
          jobTitle: '工程师',
          age: 28,
          mbti: 'INTP',
          departments: [
            {'id': 10, 'name': '研发部'}
          ],
          teams: [
            {'id': 20, 'name': '平台组'}
          ]),
      _user(4, 'zhaoliu', '赵六', '研发工程师', recordStatus: 'DISABLED'),
    ];

/// 职位名的取值集合。
List<Map<String, Object?>> positionsJson() => [
      {'label': '管理员', 'level': 3},
      {'label': '研发工程师', 'level': 2},
      {'label': '员工', 'level': 1},
    ];

/// 职称网格：技术、业务两条序列各两档，够下拉框用。
///
/// 名称与层级都照 `job-title` 那张 28 格表取，不照「看着像」编 —— 规格写的是
/// 「SHALL NOT 出现表外的名称」。先前这里摆的是「中级工程师」「一级专员」，
/// 表里没有这两个；且「技术 3 层」在表里是「工程师」，不是「高级工程师」。
List<Map<String, Object?>> jobTitlesJson() => [
      {'label': '工程师', 'level': 3, 'track': '技术'},
      {'label': '业务经理', 'level': 3, 'track': '业务'},
      {'label': '高级工程师', 'level': 5, 'track': '技术'},
      {'label': '业务总监', 'level': 5, 'track': '业务'},
    ];

List<Map<String, Object?>> departmentsJson() => [
      {
        'id': 10,
        'name': '研发部',
        'leaderId': 1,
        'leaderName': '王五',
        'members': [
          {'id': 1, 'name': '王五'},
          {'id': 3, 'name': '李四'},
        ],
      },
    ];

List<Map<String, Object?>> teamsJson() => [
      {
        'id': 20,
        'name': '平台组',
        'leaderId': 1,
        'leaderName': '王五',
        'derivedDepartmentId': 10,
        'derivedDepartmentName': '研发部',
        'members': [
          {'id': 1, 'name': '王五'},
        ],
      },
    ];

/// 组织树：公司 → 研发部 → 平台组 → 人。叶子不是可点控件，分支是。
Map<String, Object?> orgTreeJson() => {
      'id': 1,
      'label': '公司',
      'subtitle': '2 人',
      'type': 'company',
      'children': [
        {
          'id': 10,
          'label': '研发部',
          'subtitle': '负责人：王五',
          'type': 'department',
          'children': [
            {
              'id': 20,
              'label': '平台组',
              'subtitle': '负责人：王五',
              'type': 'team',
              'children': [
                {
                  'id': 3,
                  'label': '李四',
                  'subtitle': '研发工程师',
                  'type': 'user',
                  'children': <Object>[],
                },
              ],
            },
          ],
        },
      ],
    };

Map<String, Object?> _task(
  int id,
  String name,
  String priority,
  String status,
  String source, {
  required int creatorId,
  String creator = '王五',
  int entryCount = 0,
  String? detail,
  String? finishedAt,
  List<Map<String, Object?>> assignees = const [],
  List<Map<String, Object?>> entries = const [],
}) =>
    {
      'id': id,
      'name': name,
      'detail': detail,
      'priority': priority,
      'status': status,
      'source': source,
      'creatorId': creatorId,
      'creatorName': creator,
      'startTime': '2026-09-01T09:00:00',
      'endTime': '2026-09-30T18:00:00',
      'finishedAt': finishedAt,
      'entryCount': entryCount,
      'assignees': assignees,
      'entries': entries,
    };

/// 四条任务，把该露的分支都露出来：
///
/// - 进行中 / 已关闭各有 —— 「标记完成」与「重新打开」两个按钮都得上场
/// - 创建者是本人 / 不是本人各有 —— 非创建者不摆这两个按钮（规格点名的那一处）
/// - 来源个人 / 公司、紧急程度高 / 低各有 —— 三个筛选下拉都有得选
List<Map<String, Object?>> tasksJson() => [
      _task(1, '容器镜像归属改造', '高', '进行中', '公司',
          creatorId: 1,
          entryCount: 2,
          detail: '按 image_id 解析镜像',
          assignees: [
            {'id': 3, 'name': '李四'}
          ],
          entries: [
            {
              'id': 11,
              'taskId': 1,
              'taskName': '容器镜像归属改造',
              'content': '改完了 image_id 的解析',
              'createdAt': '2026-09-23T20:00:01',
            },
            {
              'id': 12,
              'taskId': 1,
              'taskName': '容器镜像归属改造',
              'content': '补了快照回落',
              'createdAt': '2026-09-23T20:00:02',
            },
          ]),
      _task(2, '导出功能', '低', '进行中', '个人',
          creatorId: 1, detail: '把月报导成表格'),
      _task(3, '日报汇总', '低', '已关闭', '公司',
          creatorId: 9, creator: '老总', finishedAt: '2026-09-20T18:00:00'),
      _task(4, '快照回落收口', '高', '已关闭', '个人',
          creatorId: 1, finishedAt: '2026-09-19T10:00:00'),
    ];

Map<String, Object?> adminStatsJson() => {
      'taskTotal': 4,
      'taskInProgress': 2,
      'taskClosed': 2,
      'userActive': 2,
      'departmentCount': 1,
      'teamCount': 1,
    };

/// 管理端的假服务端。与 fieldHandler 同形：[overrides] 的键是 `'GET /api/xxx'`。
///
/// 应答体只在这里包一层 —— `okJson` 返回的就是 `(状态码, 应答体)` 那一对，
/// 故每条路由都是 `return okJson(...)` 而不是 `return (200, okJson(...))`。
ApiHandler adminHandler({
  Map<String, (int status, Object body)> overrides = const {},
  void Function(String method, String path, String body)? onCall,
}) =>
    (method, path, body) {
      onCall?.call(method, path, body);

      final forced = overrides['$method $path'];
      if (forced != null) return forced;

      if (path == '/api/meta/admin-stats') return okJson(adminStatsJson());
      if (path == '/api/meta/positions') return okJson(positionsJson());
      if (path == '/api/meta/job-titles') return okJson(jobTitlesJson());
      if (path == '/api/meta/task-statuses') {
        return okJson(const ['进行中', '已关闭']);
      }
      if (path == '/api/meta/task-priorities') {
        return okJson(const ['高', '低']);
      }

      if (path == '/api/users' && method == 'GET') return okJson(usersJson());
      if (path == '/api/users' && method == 'POST') {
        return okJson(usersJson().first);
      }
      if (path.startsWith('/api/users/') && path.endsWith('/enable')) {
        return okJson(null);
      }
      if (path.startsWith('/api/users/') && method == 'PUT') {
        return okJson(usersJson().first);
      }
      if (path.startsWith('/api/users/') && method == 'DELETE') {
        return okJson(null);
      }

      if (path == '/api/org/tree') return okJson(orgTreeJson());
      if (path == '/api/org/departments' && method == 'GET') {
        return okJson(departmentsJson());
      }
      if (path == '/api/org/teams' && method == 'GET') return okJson(teamsJson());
      if (path.startsWith('/api/org/')) {
        // 增删改与成员变更：回一句「成了」，页面随后整页重取。
        return okJson(null);
      }

      if (path == '/api/tasks' && method == 'GET') return okJson(tasksJson());
      if (path == '/api/tasks' && method == 'POST') {
        return okJson(tasksJson().first);
      }
      if (path.endsWith('/finish') || path.endsWith('/reopen')) {
        return okJson(null);
      }
      if (path.startsWith('/api/tasks/') && method == 'PUT') {
        return okJson(tasksJson().first);
      }
      if (path.startsWith('/api/tasks/') && method == 'DELETE') {
        return okJson(null);
      }

      if (path == '/api/auth/login') {
        return okJson({'token': 'tok-admin', 'user': adminUserJson()});
      }
      if (path == '/api/auth/me') return okJson(adminUserJson());

      return noRoute(path);
    };

/// 让这个会话以管理员的身份进页面。
///
/// 走的是**真登录**这条路（POST /api/auth/login），不是往会话里塞一个假用户：
/// 页面判权限看的是 `user.position`，而「谁登录了」正是这条链路该负责的事。
Future<void> signInAsAdmin(Session session) async {
  final failure = await session.login('wangwu', 'x');
  if (failure != null) throw StateError('假服务端拒绝了这次登录：$failure');
  if (session.user?.position != '管理员') {
    throw StateError('登录后不是管理员，权限相关的按钮不会露面');
  }
}
