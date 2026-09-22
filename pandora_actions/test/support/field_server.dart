/// 员工端的假服务端：一整套「有数据」的场景，外加几个按需替换的失败场景。
///
/// 这里的数据形状必须与 lib/core/api/generated 里的模型一一对上 —— 对不上时
/// 契约客户端不会报错，只会静默地给出空值，测试便会以「页面上什么都没有」
/// 的形式失败。改模型时先来这里改。
library;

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
        'jobTitle': '中级工程师',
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
        'jobTitle': '中级工程师',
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
      if (path == '/api/tasks') return (200, allTasksJson());
      if (path == '/api/tasks/1/entries') return (200, entriesJson());
      if (path.startsWith('/api/tasks/') && path.endsWith('/entries')) {
        // 其余任务一条日志条都没有 —— 有则展示、无则不展示。
        return (200, {'success': true, 'data': <Object>[]});
      }
      if (path == '/api/tasks/calendar') return (200, calendarJson());
      if (path == '/api/profile' && method == 'GET') {
        return (200, profileJson('张三'));
      }
      if (path == '/api/profile' && method == 'PUT') {
        return (200, profileJson(putName));
      }
      if (path == '/api/profile/stats') return (200, statsJson());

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
