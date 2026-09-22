/// 员工端的假服务端：一整套「有数据」的场景，外加几个按需替换的失败场景。
///
/// 这里的数据形状必须与 lib/core/api/generated 里的模型一一对上 —— 对不上时
/// 契约客户端不会报错，只会静默地给出空值，测试便会以「页面上什么都没有」
/// 的形式失败。改模型时先来这里改。
library;

import 'dart:convert';

import 'fake_api.dart';

/// `2026-09-23` 这样的日期键。日历与绿墙都以此为准。
String dateText(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

DateTime mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// 今天（只到日）。
DateTime get today {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

const List<String> weekdayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String weekdayNameOf(DateTime date) => weekdayNames[date.weekday - 1];

/// 一条任务。
Map<String, Object?> task(
  int id,
  String name,
  String priority,
  String source, {
  int entryCount = 0,
  String? detail,
  String status = '进行中',
  String? finishedAt,
  String creator = '老总',
  int creatorId = 9,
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
      // 关闭时间只在该任务已关闭时才有 —— 与状态一起给，别让两者打架。
      'finishedAt': finishedAt,
      'entryCount': entryCount,
      'assignees': [
        {'id': 2, 'name': '我'},
      ],
      'entries': <Object>[],
    };

/// 主页四格：公司高、公司低、个人低有任务，个人高为空。
Map<String, Object?> homeJson() => {
      'success': true,
      'data': {
        'dispatchedHigh': [
          task(1, '容器镜像归属改造', '高', '公司',
              entryCount: 2, detail: '按 image_id 解析镜像'),
        ],
        'dispatchedLow': [task(3, '日报汇总', '低', '公司')],
        'createdHigh': <Object>[],
        'createdLow': [task(2, '导出功能', '低', '个人', creator: '我')],
      },
    };

/// 与我相关的全部任务。
Map<String, Object?> allTasksJson() => {
      'success': true,
      'data': [
        task(1, '容器镜像归属改造', '高', '公司', entryCount: 2),
        task(3, '日报汇总', '低', '公司'),
        task(2, '导出功能', '低', '个人', creator: '我'),
      ],
    };

/// 任务优先级取值集合。次序照服务端的枚举声明：高在前、低在后 ——
/// 表单默认取最后一档（低）就是从这里来的。
Map<String, Object?> taskPrioritiesJson() => {
      'success': true,
      'data': ['高', '低'],
    };

/// 候选关联人。`GET /api/users` 的响应。
///
/// 里面**有当前登录的张三本人**，这不是疏忽：谁能被指派由服务端定，员工端
/// 不自己把人滤掉（滤掉就是客户端自造的第二套可见范围）。自己在名单里，
/// 「给自己派活」这类组合才走得通 —— 服务端判不判是服务端的事。
Map<String, Object?> usersJson() => {
      'success': true,
      'data': [
        {
          'id': 2,
          'username': 'zhangsan',
          'name': '张三',
          'position': '研发工程师',
          // 职称一律取自 `job-title` 的 28 格表。夹具编一个听着像的表外名称
          // （如「中级工程师」「初级工程师」），等于替规格禁止的取值背书。
          'jobTitle': '工程师',
          'age': 30,
          'mbti': 'INTJ',
          'avatarUrl': null,
          'departments': [
            {'id': 1, 'name': '研发部'},
          ],
          'teams': [
            {'id': 2, 'name': '平台组'},
          ],
        },
        {
          'id': 3,
          'username': 'lisi',
          'name': '李四',
          'position': '员工',
          'jobTitle': '技术员',
          'departments': [
            {'id': 1, 'name': '研发部'},
          ],
          'teams': <Object>[],
        },
        {
          'id': 9,
          'username': 'laozong',
          'name': '老总',
          'position': '部门老总',
          'departments': [
            {'id': 1, 'name': '研发部'},
          ],
          'teams': <Object>[],
        },
      ],
    };

/// 服务端对 `POST /api/tasks` 的应答：把送来的那条收下，补上**只有服务端
/// 才定的**那几项 —— id、状态、来源、创建者。来源按「创建者是我自己」判成
/// 「个人」，与 task-management 里那条判定一致（他人派发的才是「公司」）。
///
/// 关联人也由 id 换成名字：`assignees` 在契约里是 [NamedRef]，服务端填的是
/// 名字，客户端不该自己拿 id 去别处拼一个。
Map<String, Object?> createdTaskJson(Map<String, Object?> body) {
  final assigneeIds = <int>[
    for (final id in (body['assigneeIds'] as List<dynamic>? ?? <dynamic>[]))
      if (id is num) id.toInt(),
  ];
  final byId = <int, String>{
    for (final user in (usersJson()['data'] as List<Object?>))
      if ((user as Map<String, Object?>)['id'] is num)
        (user['id'] as num).toInt(): (user['name'] ?? '') as String,
  };
  return {
    'id': 100,
    'name': body['name'],
    'detail': body['detail'],
    'priority': body['priority'],
    'status': '进行中',
    'source': '个人',
    'creatorId': 2,
    'creatorName': '张三',
    'startTime': body['startTime'],
    'endTime': body['endTime'],
    'entryCount': 0,
    'assignees': [
      for (final id in assigneeIds) {'id': id, 'name': byId[id] ?? '用户 $id'},
    ],
    'entries': <Object>[],
  };
}

/// 任务 1 下的两条日志条。
Map<String, Object?> entriesJson() => {
      'success': true,
      'data': [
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
      ],
    };

/// 本月：只有今天有任务。
Map<String, Object?> calendarJson() => {
      'success': true,
      'data': {
        'year': today.year,
        'month': today.month,
        'days': [
          {
            'date': dateText(today),
            'tasks': [task(1, '容器镜像归属改造', '高', '公司', entryCount: 2)],
          },
        ],
      },
    };

Map<String, Object?> profileJson(String name) => {
      'success': true,
      'data': {
        'id': 1,
        'username': 'zhangsan',
        'name': name,
        'position': '研发工程师',
        'jobTitle': '工程师',
        'age': 30,
        'mbti': 'INTJ',
        'avatarUrl': null,
        'departments': [
          {'id': 1, 'name': '研发部'},
        ],
        'teams': [
          {'id': 2, 'name': '平台组'},
        ],
      },
    };

/// 近一年的绿墙：让四档颜色都出现。
Map<String, Object?> statsJson() {
  final now = today;
  return {
    'success': true,
    'data': {
      'entryCount': 12,
      'journalCount': 5,
      'workTaskCount': 3,
      'heatmap': [
        for (var i = 364; i >= 0; i--)
          {
            'date': dateText(DateTime(now.year, now.month, now.day - i)),
            'count': i % 6 == 0
                ? 5
                : i % 4 == 0
                    ? 2
                    : i % 3 == 0
                        ? 1
                        : 0,
          },
      ],
    },
  };
}

/// 今天那条日志：有正文、有引用任务、有拆解出的两条日志条。
Map<String, Object?> journalJson() => {
      'success': true,
      'data': {
        'id': 7,
        'logDate': dateText(today),
        'contentToday': '重构了容器镜像归属的取数路径。',
        'contentPlan': '明天把快照回落的边界补上。',
        'updatedAt': '2026-09-23T21:00:00',
        'referencedTasks': [
          {'id': 1, 'name': '容器镜像归属改造'},
        ],
        'entries': [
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
        ],
      },
    };

/// 这一天还没写日志（data 为 null）。
Map<String, Object?> noJournalJson() => {'success': true, 'data': null};

/// 历史日志：三条。
Map<String, Object?> historyJson() => {
      'success': true,
      'data': [
        for (var i = 1; i <= 3; i++)
          {
            'id': 100 + i,
            'logDate': dateText(DateTime(today.year, today.month, today.day - i)),
            'excerpt': '第 $i 天的日志摘要',
            'entryCount': i,
          },
      ],
    };

/// AI 页：客观数据 + 一份完整的报告。
Map<String, Object?> insightJson() => {
      'success': true,
      'data': {
        'objective': {
          'taskTotal': 3,
          'taskInProgress': 2,
          'taskClosed': 1,
          'closedRatio': 0.33,
          'journalCount': 5,
          'entryCount': 12,
          'taskSeries': [
            for (var i = 13; i >= 0; i--)
              {
                'date': dateText(DateTime(today.year, today.month, today.day - i)),
                'count': i % 3,
              },
          ],
        },
        'report': {
          'id': 9,
          'reportDate': dateText(today),
          'portrait': '偏好先跑通链路再补边界。',
          'recentAdvice': '把容器镜像那条收口后再开新线。',
          'careerAdvice': '沿着平台工程方向继续加深。',
        },
        'reportUnavailableReason': null,
      },
    };

/// 用户信息：与 profileJson 同一个人的另一种取法。
Map<String, Object?> currentUserJson({String position = '研发工程师'}) => {
      'success': true,
      'data': {
        'id': 2,
        'username': 'zhangsan',
        'name': '张三',
        'position': position,
        'jobTitle': '工程师',
        'age': 30,
        'mbti': 'INTJ',
        'avatarUrl': null,
        'departments': ['研发部'],
        'teams': ['平台组'],
      },
    };

/// 员工端的假服务端。
///
/// [overrides] 里的键是 `'GET /api/xxx'`，命中即原样返回 —— 用来把某一条路径
/// 换成失败、或换成另一份数据，其余路径照旧。
ApiHandler fieldHandler({
  Map<String, (int status, Object body)> overrides = const {},
  void Function(String method, String path, String body)? onCall,
  String putName = '张三丰',
  Object? journal,
  Object? insight,
  Object? analyze,
}) =>
    (method, path, body) {
      onCall?.call(method, path, body);

      final forced = overrides['$method $path'];
      if (forced != null) return forced;

      if (path == '/api/tasks/home') return (200, homeJson());
      // 同一路径两种方法：GET 取清单，POST 建一条。POST 必须回一条**任务**
      // （契约是 ApiResponseTaskView）—— 回一份清单会让客户端在解析时炸掉，
      // 那看着像会话失效，排查方向全错。
      if (path == '/api/tasks' && method == 'GET') return (200, allTasksJson());
      if (path == '/api/tasks' && method == 'POST') {
        final decoded = jsonDecode(body);
        return (
          200,
          {
            'success': true,
            'data': createdTaskJson(
              decoded is Map ? decoded.cast<String, Object?>() : <String, Object?>{},
            ),
          }
        );
      }
      if (path == '/api/tasks/1/entries') return (200, entriesJson());
      if (path.startsWith('/api/tasks/') && path.endsWith('/entries')) {
        // 其余任务一条日志条都没有 —— 有则展示、无则不展示。
        return (200, {'success': true, 'data': <Object>[]});
      }
      // 单条任务：员工端在「标记完成 / 重新打开」成功之后重取这一条用
      // （GET /api/tasks/{id}）。这里按基线清单里那一条原样回 —— 动作真的
      // 改变了状态的那几屏要的是**有状态**的假服务端，那些在
      // test/button_coverage_field_test.dart 里各自搭（见 _finishingApi）。
      final single = RegExp(r'^/api/tasks/(\d+)$').firstMatch(path);
      if (single != null && method == 'GET') {
        final id = int.parse(single.group(1)!);
        for (final item in allTasksJson()['data']! as List<Object?>) {
          if ((item as Map<String, Object?>)['id'] == id) {
            return (200, {'success': true, 'data': item});
          }
        }
        return noRoute(path);
      }
      if (path == '/api/tasks/calendar') return (200, calendarJson());
      if (path == '/api/profile' && method == 'GET') {
        return (200, profileJson('张三'));
      }
      if (path == '/api/profile' && method == 'PUT') {
        return (200, profileJson(putName));
      }
      if (path == '/api/profile/stats') return (200, statsJson());

      // ── 取值集合与人员 ──
      if (path == '/api/meta/task-priorities') return (200, taskPrioritiesJson());
      if (path == '/api/users') return (200, usersJson());

      // ── 日志页 ──
      if (path == '/api/journals/tasks') return (200, allTasksJson());
      if (path == '/api/journals/history') return (200, historyJson());
      if (path == '/api/journals' && method == 'GET') {
        return (200, journal ?? journalJson());
      }
      if (path == '/api/journals' && method == 'POST') {
        // 保存成功即服务端已拆解完 —— 客户端据此 pop(true) 回日志页。
        return (200, journal ?? journalJson());
      }

      // ── AI 页 ──
      if (path == '/api/ai/insight') return (200, insight ?? insightJson());
      if (path == '/api/ai/analyze') {
        return (200, analyze ?? insightJson());
      }

      // ── 会话 ──
      if (path == '/api/auth/login') {
        return (
          200,
          {
            'success': true,
            'data': {
              'token': 'tok-field',
              'user': currentUserJson()['data'],
            },
          }
        );
      }
      if (path == '/api/auth/me') return (200, currentUserJson());

      return noRoute(path);
    };

/// 部署目标上的实情：AI 密钥尚未生效，重新分析会拿到 502。
///
/// 这类用例要断言的是「服务端拒绝时客户端如实报错」，不是断言成功。
(int, Object) aiAnalyzeUnavailable() => failJson(
      502,
      '分析未完成：模型服务不可用（AI 凭据未在部署目标生效）',
    );
