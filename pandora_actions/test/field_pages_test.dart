import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/session/session.dart';
import 'package:pandora_actions/core/session/session_scope.dart';
import 'package:pandora_actions/field/pages/calendar_page.dart';
import 'package:pandora_actions/field/pages/home_page.dart';
import 'package:pandora_actions/field/pages/profile_page.dart';

/// 临时的员工端三页冒烟：用一层假 HTTP 按路径给应答，不碰网络。
typedef Handler = (int status, Object body) Function(
  String method,
  String path,
  String requestBody,
);

void main() {
  Map<String, Object?> task(
    int id,
    String name,
    String priority,
    String source, {
    int entryCount = 0,
    String? detail,
  }) => {
    'id': id,
    'name': name,
    'detail': detail,
    'priority': priority,
    'status': '进行中',
    'source': source,
    'creatorId': 9,
    'creatorName': source == '个人' ? '我' : '老总',
    'startTime': '2026-09-01T09:00:00',
    'endTime': '2026-09-30T18:00:00',
    'entryCount': entryCount,
    'assignees': [
      {'id': 2, 'name': '我'},
    ],
    'entries': <Object>[],
  };

  /// 四格：公司高、公司低、个人低有任务，个人高为空。
  final homeJson = {
    'success': true,
    'data': {
      'dispatchedHigh': [
        task(1, '容器镜像归属改造', '高', '公司',
            entryCount: 2, detail: '按 image_id 解析镜像'),
      ],
      'dispatchedLow': [task(3, '日报汇总', '低', '公司')],
      'createdHigh': <Object>[],
      'createdLow': [task(2, '导出功能', '低', '个人')],
    },
  };

  final allTasksJson = {
    'success': true,
    'data': [
      task(1, '容器镜像归属改造', '高', '公司', entryCount: 2),
      task(3, '日报汇总', '低', '公司'),
      task(2, '导出功能', '低', '个人'),
    ],
  };

  final entriesJson = {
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

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  const weekdayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  final todayName = weekdayNames[today.weekday - 1];

  /// 与今天同一周、同一月，但不是今天的那一天 —— 用来验「点日期＝选中」。
  DateTime pickOtherDay() {
    final monday = _mondayOf(today);
    for (var i = 0; i < 7; i++) {
      final d = DateTime(monday.year, monday.month, monday.day + i);
      if (d.year == today.year && d.month == today.month && d.day != today.day) {
        return d;
      }
    }
    return today;
  }

  final otherDay = pickOtherDay();
  final calendarJson = {
    'success': true,
    'data': {
      'year': now.year,
      'month': now.month,
      'days': [
        {
          'date': _key(today),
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
  final statsJson = {
    'success': true,
    'data': {
      'entryCount': 12,
      'journalCount': 5,
      'workTaskCount': 3,
      'heatmap': [
        for (var i = 364; i >= 0; i--)
          {
            'date': _key(DateTime(now.year, now.month, now.day - i)),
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

  Future<void> runWith(
    Handler handler,
    Future<void> Function(Session) body,
  ) async {
    // Session 一构造就把 chopper 客户端建好，故必须在假 HTTP 的 zone 里构造。
    await HttpOverrides.runZoned(() async {
      final session = Session();
      addTearDown(session.dispose);
      await body(session);
    }, createHttpClient: (_) => _FakeClient(handler));
  }

  Future<void> pump(WidgetTester tester, Session session, Widget page) async {
    tester.view.physicalSize = const Size(1080, 2070);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SessionScope(session: session, child: MaterialApp(home: page)),
    );
    await tester.pumpAndSettle();
  }

  Handler fieldHandler({
    Object? home,
    Object? profile,
    Object? stats,
    void Function(String method, String path, String body)? onCall,
    String putName = '张三丰',
  }) =>
      (method, path, body) {
        onCall?.call(method, path, body);
        if (path == '/api/tasks/home') return (200, home ?? homeJson);
        if (path == '/api/tasks') return (200, allTasksJson);
        if (path == '/api/tasks/1/entries') return (200, entriesJson);
        if (path.startsWith('/api/tasks/') && path.endsWith('/entries')) {
          // 其余任务一条日志条都没有 —— 有则展示、无则不展示。
          return (200, {'success': true, 'data': <Object>[]});
        }
        if (path == '/api/tasks/calendar') return (200, calendarJson);
        if (path == '/api/profile' && method == 'GET') {
          return (200, profile ?? profileJson('张三'));
        }
        if (path == '/api/profile' && method == 'PUT') {
          return (200, profileJson(putName));
        }
        if (path == '/api/profile/stats') return (200, stats ?? statsJson);
        return (
          404,
          {
            'success': false,
            'error': {'message': '没这条路径: $path'},
          }
        );
      };

  testWidgets('主页：四格齐备，任务就地展开看得到详情与日志条', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldHomePage());
      expect(tester.takeException(), isNull);

      expect(find.text('他人派发 · 高'), findsOneWidget);
      expect(find.text('他人派发 · 低'), findsOneWidget);
      expect(find.text('自己创建 · 高'), findsOneWidget);
      expect(find.text('自己创建 · 低'), findsOneWidget);
      // 只有「自己创建 · 高」是空的
      expect(find.text('暂无任务'), findsOneWidget);
      expect(find.text('容器镜像归属改造'), findsOneWidget);

      await tester.tap(find.text('容器镜像归属改造'));
      await tester.pumpAndSettle();

      expect(find.textContaining('按 image_id 解析镜像'), findsOneWidget);
      expect(find.text('日志条：2 条'), findsOneWidget);
      expect(find.text('日志条'), findsOneWidget);
      expect(find.textContaining('改完了 image_id 的解析'), findsOneWidget);
      expect(find.textContaining('补了快照回落'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：没有日志条的任务展开后照常显示详情，日志条区域为空', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldHomePage());

      await tester.tap(find.text('日报汇总'));
      await tester.pumpAndSettle();

      expect(find.text('日志条：0 条'), findsOneWidget);
      // 没有日志条区域，也不报错
      expect(find.text('日志条'), findsNothing);
      expect(find.textContaining('无法连接'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：点板块标题进该格的完整内容，按来源与优先级筛', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldHomePage());

      await tester.tap(find.text('他人派发 · 高'));
      await tester.pumpAndSettle();

      // 进的是同名的那一格的完整内容
      expect(find.text('他人派发 · 高'), findsOneWidget);
      expect(find.text('容器镜像归属改造'), findsOneWidget);
      // 同月同日不同格的两条都不在
      expect(find.text('日报汇总'), findsNothing);
      expect(find.text('导出功能'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：取数失败给重试，不白屏', (tester) async {
    final handler = fieldHandler(
      home: {
        'success': false,
        'error': {'message': '服务端开小差了'},
      },
    );
    await runWith(handler, (session) async {
      await pump(tester, session, const FieldHomePage());
      // 错的是响应体不是状态码，故这里 200 + success:false 也走失败分支
      expect(find.text('重试'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：月视图是月标题 + 周条 + 当日列表三段', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldCalendarPage());
      expect(tester.takeException(), isNull);

      // 大号月标题
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      // 周条：周一…周日七列
      for (final name in const ['周一', '周二', '周三', '周四', '周五', '周六', '周日']) {
        expect(find.text(name), findsOneWidget);
      }
      // 有安排的日带圆点：本月只有今天有任务
      expect(find.byWidgetPredicate(_isDot), findsOneWidget);
      // 当日列表：选中的是今天
      expect(find.text('${today.month} 月 ${today.day} 日 $todayName'),
          findsOneWidget);
      expect(find.text('共 1 项任务'), findsOneWidget);
      expect(find.text('容器镜像归属改造'), findsOneWidget);
      expect(find.text('查看当天'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：点日期＝选中并就地刷新列表，不跳页', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldCalendarPage());

      await tester.tap(find.text('${otherDay.day}'));
      await tester.pumpAndSettle();

      // 还在月视图这一页
      expect(find.text('视图'), findsOneWidget);
      expect(
        find.text(
          '${otherDay.month} 月 ${otherDay.day} 日 '
          '${weekdayNames[otherDay.weekday - 1]}',
        ),
        findsOneWidget,
      );
      expect(find.text('这一天没有任务'), findsOneWidget);
      expect(find.text('容器镜像归属改造'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：再点已选中的日期进日视图', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldCalendarPage());

      // 初始选中的就是今天，再点一次＝进日视图
      await tester.tap(find.text('${today.day}'));
      await tester.pumpAndSettle();

      expect(find.text('视图'), findsNothing);
      expect(
        find.textContaining('${today.month} 月 ${today.day} 日'),
        findsNWidgets(2), // AppBar 与列表头各一处
      );
      expect(find.textContaining('共 1 项任务'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：「查看当天」也进日视图', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldCalendarPage());
      await tester.tap(find.text('查看当天'));
      await tester.pumpAndSettle();
      expect(find.text('视图'), findsNothing);
      expect(find.text('容器镜像归属改造'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：周条按周翻页，到本月边界即止', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldCalendarPage());

      // 换到下个月：选中落到 1 号，周条落到本月第一周
      await tester.tap(find.byTooltip('下个月'));
      await tester.pumpAndSettle();
      final next = DateTime(today.year, today.month + 1, 1);
      expect(
        find.text('${next.year}.${next.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      final firstMonday = _mondayOf(DateTime(next.year, next.month, 1));
      expect(find.text(_rangeLabel(firstMonday)), findsOneWidget);
      expect(_enabled(tester, '上一周'), isFalse);
      expect(_enabled(tester, '下一周'), isTrue);

      await tester.tap(find.byTooltip('下一周'));
      await tester.pumpAndSettle();
      final second = DateTime(
        firstMonday.year,
        firstMonday.month,
        firstMonday.day + 7,
      );
      expect(find.text(_rangeLabel(second)), findsOneWidget);
      expect(_enabled(tester, '上一周'), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：取数失败不白屏，给重试', (tester) async {
    (int, Object) failing(String method, String path, String body) {
      if (path == '/api/tasks/calendar') {
        return (
          500,
          {
            'success': false,
            'error': {'message': '服务端开小差了'},
          }
        );
      }
      return fieldHandler()(method, path, body);
    }

    await runWith(failing, (session) async {
      await pump(tester, session, const FieldCalendarPage());
      expect(find.text('重试'), findsOneWidget);
      expect(find.text('服务端开小差了'), findsOneWidget);
      // 月标题与周条照常在那儿
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('我的：头像、标识、职称、统计与绿墙都在', (tester) async {
    await runWith(fieldHandler(), (session) async {
      await pump(tester, session, const FieldProfilePage());
      expect(tester.takeException(), isNull);

      expect(find.text('张三'), findsOneWidget);
      expect(find.textContaining('@zhangsan'), findsOneWidget);
      expect(find.text('职称：中级工程师'), findsOneWidget);
      expect(find.text('职位：研发工程师'), findsOneWidget);
      expect(find.textContaining('研发部'), findsOneWidget);

      // 工作量 = 挂有日志条的任务数，不是完成任务数
      expect(find.text('工作量'), findsOneWidget);
      expect(find.text('挂有日志条的任务'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      // 绿墙：一年 365 格
      expect(find.text('活跃度'), findsOneWidget);
      expect(find.textContaining('近一年'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('我的：改个人信息落库后回到本页即刻可见', (tester) async {
    final seen = <String>[];
    await runWith(
      fieldHandler(onCall: (m, p, b) => seen.add('$m $p $b')),
      (session) async {
        await pump(tester, session, const FieldProfilePage());
        expect(find.text('张三'), findsOneWidget);

        await tester.tap(find.text('修改个人信息'));
        await tester.pumpAndSettle();
        expect(find.text('修改个人信息'), findsOneWidget); // 只剩 AppBar

        await tester.enterText(find.byType(TextFormField).first, '张三丰');
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();

        expect(find.text('张三丰'), findsOneWidget);
        expect(
          seen.any((s) => s.startsWith('PUT /api/profile') && s.contains('张三丰')),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets('我的：切走再切回会重取统计', (tester) async {
    var statsCalls = 0;
    final handler = fieldHandler(
      onCall: (m, p, b) {
        if (p == '/api/profile/stats') statsCalls++;
      },
    );
    await runWith(handler, (session) async {
      var index = 0;
      late StateSetter setIndex;
      tester.view.physicalSize = const Size(1080, 2070);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        SessionScope(
          session: session,
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setIndex = setState;
                return Scaffold(
                  body: IndexedStack(
                    index: index,
                    children: const [
                      FieldProfilePage(),
                      Center(child: Text('别处')),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(statsCalls, 1);

      setIndex(() => index = 1);
      await tester.pumpAndSettle();
      expect(find.text('别处'), findsOneWidget);

      setIndex(() => index = 0);
      await tester.pumpAndSettle();
      expect(statsCalls, 2);
      expect(tester.takeException(), isNull);
    });
  });
}

String _key(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

DateTime _mondayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day - (date.weekday - 1));

/// 周条上那条范围标签，如「9月28日 – 10月4日」。
String _rangeLabel(DateTime monday) {
  final end = DateTime(monday.year, monday.month, monday.day + 6);
  return '${monday.month}月${monday.day}日 – ${end.month}月${end.day}日';
}

/// 周条上那个 5×5 的圆点。
bool _isDot(Widget widget) {
  if (widget is! Container) return false;
  final decoration = widget.decoration;
  return widget.constraints?.maxWidth == 5 &&
      widget.constraints?.maxHeight == 5 &&
      decoration is BoxDecoration &&
      decoration.shape == BoxShape.circle;
}

/// 带某个 tooltip 的那个按钮此刻可不可点。
bool _enabled(WidgetTester tester, String tooltip) {
  final finder = find.ancestor(
    of: find.byTooltip(tooltip),
    matching: find.byType(IconButton),
  );
  return tester.widget<IconButton>(finder).onPressed != null;
}

// ── 假 HTTP ─────────────────────────────────────────────────────

class _FakeClient implements HttpClient {
  _FakeClient(this.handler);

  final Handler handler;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(method, url, handler);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.method, this.uri, this.handler);

  @override
  final String method;
  @override
  final Uri uri;
  final Handler handler;
  final _FakeHeaders _headers = _FakeHeaders();
  final List<int> _bytes = <int>[];

  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.forEach(_bytes.addAll);
  }

  @override
  Future<HttpClientResponse> close() async {
    final (status, body) = handler(
      method,
      uri.path,
      utf8.decode(_bytes, allowMalformed: true),
    );
    return _FakeResponse(status, jsonEncode(body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.statusCode, this.body);

  final String body;

  @override
  final int statusCode;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  int get contentLength => -1;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => '';

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(utf8.encode(body)).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, List<String>> _values = {
    'content-type': <String>['application/json; charset=utf-8'],
  };

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = value is List
        ? value.map((e) => '$e').toList()
        : <String>['$value'];
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} 未实现');
}
