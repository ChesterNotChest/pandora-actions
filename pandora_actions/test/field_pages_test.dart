import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/session/session_scope.dart';
import 'package:pandora_actions/core/widgets/drag_text.dart';
import 'package:pandora_actions/field/pages/calendar_page.dart';
import 'package:pandora_actions/field/pages/home_page.dart';
import 'package:pandora_actions/field/pages/profile_page.dart';

import 'support/fake_api.dart';
import 'support/field_server.dart';

/// 员工端三页的**行为**测试：页面在各种服务端应答下的样子与反应。
///
/// 与它互补的是 test/button_coverage_field_test.dart —— 那份用例保证页面上每个
/// 可点控件都被点过一遍。两者共用 test/support 下的假 HTTP 层与数据夹具。
void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final todayName = weekdayNameOf(today);

  /// 与今天同一周、同一月，但不是今天的那一天 —— 用来验「点日期＝选中」。
  DateTime pickOtherDay() {
    final monday = mondayOf(today);
    for (var i = 0; i < 7; i++) {
      final d = DateTime(monday.year, monday.month, monday.day + i);
      if (d.year == today.year && d.month == today.month && d.day != today.day) {
        return d;
      }
    }
    return today;
  }

  final otherDay = pickOtherDay();

  testWidgets('主页：四格齐备，任务就地展开看得到详情与日志条', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());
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

  testWidgets('主页：四格等大、铺满可用区域，空态与满态一般高', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

      // 四个板块的矩形：宽高逐个相同 —— 高度是外层分的那一份，与格里有
      // 几条任务无关（「自己创建 · 高」是空的，另外三格有货）。
      final rects = <Rect>[
        for (final key in _panelKeys)
          tester.getRect(find.byKey(ValueKey<String>('panel-$key'))),
      ];
      for (final rect in rects) {
        expect(rect.width, closeTo(rects.first.width, 0.01));
        expect(rect.height, closeTo(rects.first.height, 0.01));
      }
      // 两行两列：上行在上、下行在下，同行的两块并排
      expect(rects[0].top, closeTo(rects[1].top, 0.01));
      expect(rects[2].top, closeTo(rects[3].top, 0.01));
      expect(rects[2].top, greaterThan(rects[0].bottom));
      expect(rects[0].right, lessThan(rects[1].left));
      // 填满可用区域：四块加中间的缝，把页面横向占满、纵向也占到底
      final body = tester.getRect(find.byType(Scaffold));
      expect(rects[0].left, greaterThan(body.left));
      expect(rects[3].right, lessThan(body.right));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：任务名单行不换行，横向拖得动', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

      final name = tester.widget<Text>(find.text('容器镜像归属改造'));
      expect(name.maxLines, 1);
      expect(name.softWrap, isFalse);
      // 名字包在一个横向滚动区里 —— 拖它就能看完长名字
      expect(
        find.ancestor(
          of: find.text('容器镜像归属改造'),
          matching: find.byWidgetPredicate(
            (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：任务名放得下时不出现拖动提示', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

      // 这条名字只占格子的一小半。依 design-language 的「未超出时不出现拖动
      // 提示」，此刻 SHALL NOT 有任何提示 —— 那不是可有可无的细节：常挂的提示
      // 会把末尾那几个字永远盖住，拖到底也读不全。
      final strip = _taskNameStrip(1);
      expect(strip, findsOneWidget);
      expect(_moreHintOf(strip), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：任务名放不下时右缘压着渐隐，拖到底就撤掉', (tester) async {
    // 同一条任务，只把名字换成长得放不下的一句：单行不折行，远远超出格子。
    await runWithApi(
      fieldHandler(
        overrides: {
          'GET /api/tasks/home': (
            200,
            {
              'success': true,
              'data': {
                'dispatchedHigh': [
                  task(1, _longName, '高', '公司', entryCount: 2),
                ],
                'dispatchedLow': <Object>[],
                'createdHigh': <Object>[],
                'createdLow': <Object>[],
              },
            }
          ),
        },
      ),
      (session) async {
        await pumpPage(tester, session, const FieldHomePage());

        final strip = _taskNameStrip(1);
        expect(strip, findsOneWidget);
        expect(find.text(_longName), findsOneWidget);
        // 右边确实还压着内容：提示在
        expect(_moreHintOf(strip), findsOneWidget);

        final scroll = _stripScroll(tester, strip);
        expect(scroll.maxScrollExtent, greaterThan(0));

        // 拖一小段：后头还有大半没看到，提示跟着留在右缘 —— 它挂不挂看的是
        // 「右边还剩没剩」，不是「拖过了没有」。（先认下确实拖动了，否则这句
        // 「提示还在」什么也没验到。）
        await tester.drag(strip, const Offset(-80, 0));
        await tester.pumpAndSettle();
        expect(scroll.pixels, greaterThan(0));
        expect(_moreHintOf(strip), findsOneWidget);

        // 一直拖到底：末尾那几个字露出来了，提示这时才撤。距离按滚动区自己
        // 报的余量取，不写死数字 —— 名字多长、格子多宽都会变，唯独「到底」
        // 是这条要钉住的那件事。
        await tester.drag(
          strip,
          Offset(-(scroll.maxScrollExtent - scroll.pixels) - 40, 0),
        );
        await tester.pumpAndSettle();
        // 确实到底了 —— 下一条「提示撤了」是由此而来的，不是碰巧
        expect(scroll.pixels, closeTo(scroll.maxScrollExtent, 0.01));

        // 末尾那几个字读得到了，提示随之撤掉 —— 提示只在真的还有内容时挂着，
        // 拖到底还挂着就等于把那几个字永久盖住
        expect(find.text(_longName), findsOneWidget);
        expect(_moreHintOf(strip), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets('主页：展开从那一行长到铺满屏幕，点任意处收起，且不是弹窗', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

      final row = find.byKey(const ValueKey<String>('task-1'));
      final rowRect = tester.getRect(row);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

      await tester.tap(row);
      // 只泵一帧：动画的起点就是这一行。
      await tester.pump();
      final panel = find.byKey(const ValueKey<String>('task-expand-panel'));
      final started = tester.getRect(panel);
      expect(started.left, closeTo(rowRect.left, 1));
      expect(started.top, closeTo(rowRect.top, 1));
      expect(started.width, closeTo(rowRect.width, 1));
      // 不是真弹窗：没有 Dialog，也没有多出一层路由（「主页」还压在下头）
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('主页'), findsOneWidget);

      // 播完之后铺满屏幕
      await tester.pumpAndSettle();
      final grown = tester.getRect(panel);
      expect(grown.left, closeTo(0, 1));
      expect(grown.top, closeTo(0, 1));
      expect(grown.width, closeTo(screen.width, 1));
      expect(grown.height, closeTo(screen.height, 1));

      // 点任意处收起（这里点的是面板正中偏下，落在内容里而不是遮罩上）
      await tester.tapAt(
        Offset(grown.center.dx, grown.center.dy + screen.height / 6),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      // 收起之后那一行还在原处
      expect(tester.getRect(row), rowRect);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：展开层铺满整屏，但内容让开系统栏', (tester) async {
    // 真机上撞见过：面板铺到状态栏底下，标题与右上角那句提示跟系统的时间、
    // 电量叠在一起。修法是给**内容**让出安全区 —— 面板与遮罩照旧铺满整屏。
    //
    // 这里给的是**物理**像素（`MediaQueryData` 会按 devicePixelRatio 折成
    // 逻辑像素，见 `EdgeInsets.fromViewPadding`），故断言也换算回逻辑像素：
    // 顶 132 物理 = 44 逻辑（状态栏），底 72 物理 = 24 逻辑（手势条）。
    tester.view.padding = const FakeViewPadding(top: 132, bottom: 72);
    addTearDown(tester.view.resetPadding);
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

      final row = find.byKey(const ValueKey<String>('task-1'));
      final rowRect = tester.getRect(row);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final insets = EdgeInsets.fromViewPadding(
        tester.view.padding,
        tester.view.devicePixelRatio,
      );

      await tester.tap(row);
      // 起点仍是那一行的矩形：安全区只加在内容上，不加在起点上。
      await tester.pump();
      final panel = find.byKey(const ValueKey<String>('task-expand-panel'));
      expect(tester.getRect(panel).top, closeTo(rowRect.top, 1));

      await tester.pumpAndSettle();
      final grown = tester.getRect(panel);
      expect(grown.top, closeTo(0, 1));
      expect(grown.height, closeTo(screen.height, 1));

      // 标题落在状态栏下方
      final title = find.descendant(
        of: panel,
        matching: find.text('容器镜像归属改造'),
      );
      expect(tester.getRect(title).top, greaterThanOrEqualTo(insets.top));
      // 右上角那句提示同理
      expect(
        tester.getRect(find.descendant(
          of: panel,
          matching: find.text('点任意处收起'),
        )).top,
        greaterThanOrEqualTo(insets.top),
      );
      // 底部那条也留出来：列表尾巴不钻到手势条底下
      final list = tester.widget<ListView>(
        find.descendant(of: panel, matching: find.byType(ListView)),
      );
      expect(list.padding, EdgeInsets.fromLTRB(20, 14, 20, 28 + insets.bottom));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('主页：没有日志条的任务展开后照常显示详情，日志条区域为空', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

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
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldHomePage());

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
      overrides: {
        'GET /api/tasks/home': (
          200,
          {
            'success': false,
            'error': {'message': '服务端开小差了'},
          }
        ),
      },
    );
    await runWithApi(handler, (session) async {
      await pumpPage(tester, session, const FieldHomePage());
      // 错的是响应体不是状态码，故这里 200 + success:false 也走失败分支
      expect(find.text('重试'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：月视图是月标题 + 星期表头 + 整月网格，任务画成横条', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());
      expect(tester.takeException(), isNull);

      // 大号月标题
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      // 星期表头：一…日，周一起（与草图一致）
      for (final name in _weekdayChars) {
        expect(find.text(name), findsOneWidget);
      }
      // 整月网格：从 1 号到月末，每一天都在
      final lastDay = DateTime(now.year, now.month + 1, 0).day;
      for (final day in [1, 15, lastDay]) {
        expect(
          find.byKey(
            ValueKey('day-${dateText(DateTime(now.year, now.month, day))}'),
          ),
          findsOneWidget,
        );
      }
      // 今天那一列带实心方块
      expect(find.byWidgetPredicate(_isTodayBadge), findsOneWidget);
      // 有安排的任务画成了横条：小圆点那套已经不在
      expect(find.byWidgetPredicate(_isDot), findsNothing);
      // 夹具里那条任务跨整月，跨几周就有几段条
      expect(_allBars(), findsNWidgets(_fixtureSegments(now)));

      // 周条那三段已经不在：周视图是被规格禁掉的形态
      expect(find.byTooltip('上一周'), findsNothing);
      expect(find.byTooltip('下一周'), findsNothing);
      expect(find.text('查看当天'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：条按真实起止横跨天数列，跨若干周就切若干段', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      // 夹具那条任务（见 support/field_server.dart）的真实起止，裁到本月。
      final first = DateTime(now.year, now.month, 1);
      final last = DateTime(now.year, now.month + 1, 0);
      final start = _fixtureStart.isBefore(first) ? first : _fixtureStart;
      final end = _fixtureEnd.isAfter(last) ? last : _fixtureEnd;
      // 本月不是 2026 年 9 月时这条任务的区间落不到网格上，跳过几何断言。
      if (start.isAfter(last) || end.isBefore(start)) return;

      // 起始那一天所在的列：条**恰好**从这一列的左边开始（只留 1.5px 的
      // 圆角缝），不是从它被归档的那一天、也不是整行从头开始。
      final row = _weekRowOf(start);
      final bar = tester.getRect(find.byKey(ValueKey('bar-1-w$row')));
      final startCol =
          tester.getRect(find.byKey(ValueKey('day-${dateText(start)}')));
      expect(bar.left, closeTo(startCol.left, 2));

      // 截止那一天所在的列：条的右端也压在这一列的右边（同样只留圆角缝）。
      final endRow = _weekRowOf(end);
      final endBar = tester.getRect(find.byKey(ValueKey('bar-1-w$endRow')));
      final endCol = tester.getRect(find.byKey(ValueKey('day-${dateText(end)}')));
      expect(endBar.right, closeTo(endCol.right, 2));

      // 被周界切断的那一端不做圆角、也不留缝 —— 两段看上去是一根条断成
      // 两截，而不是各自独立的两根。起始那一行正是最典型的：左端是任务的
      // 真开始（圆角），右端被周界切开（方角）。
      final weekStart =
          DateTime(start.year, start.month, start.day - (start.weekday - 1));
      final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
      final head = tester.widget<Container>(find.byKey(ValueKey('bar-1-w$row')));
      final radius =
          (head.decoration! as BoxDecoration).borderRadius! as BorderRadius;
      expect(
        radius.topLeft,
        // 任务的真开始落在上月时，这一端才是被切开的。
        _fixtureStart.isBefore(first) ? Radius.zero : const Radius.circular(4),
      );
      expect(
        radius.topRight,
        end.isAfter(weekEnd) ? Radius.zero : const Radius.circular(4),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：同一天堆叠超出该行高度，压住这一行上下拖看得到全部', (tester) async {
    // 十条任务全落在同一天、区间完全重叠 —— 一条一条占满车道。行高是外层
    // 等分给的，这一行必定装不下；旧的「只画前四条 + 行尾写一句计数」在这里
    // 会让后几条永远看不到。
    final day = dateText(today);
    String at(int hour) =>
        '${day}T${hour.toString().padLeft(2, '0')}:00:00';
    Map<String, Object?> entry(int id, String name, String priority) => {
          'id': id,
          'name': name,
          'detail': null,
          'priority': priority,
          'status': '进行中',
          'source': '公司',
          'creatorId': 9,
          'creatorName': '老总',
          'startTime': at(9),
          'endTime': at(18),
          'entryCount': 0,
          'assignees': <Object>[],
          'entries': <Object>[],
        };
    final handler = fieldHandler(
      overrides: {
        'GET /api/tasks/calendar': (
          200,
          {
            'success': true,
            'data': {
              'year': today.year,
              'month': today.month,
              'days': [
                {
                  'date': day,
                  'tasks': [
                    entry(20, '重叠一', '低'),
                    entry(21, '重叠二', '低'),
                    entry(22, '重叠三', '低'),
                    entry(23, '重叠四', '低'),
                    entry(24, '重叠五', '低'),
                    entry(25, '重叠六', '低'),
                    entry(26, '重叠七', '低'),
                    entry(27, '重叠八', '低'),
                    entry(28, '重叠九', '低'),
                    entry(29, '重叠高', '高'),
                  ],
                },
              ],
            },
          }
        ),
      },
    );
    await runWithApi(handler, (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      final row = _weekRowOf(today);
      final rowKey = ValueKey<String>('week-${now.year}-${now.month}-$row');
      final rowRect = tester.getRect(find.byKey(rowKey));

      // 高优先级那条在，且排在最上面 —— 取舍不因装不下而丢
      final high = find.byKey(ValueKey('bar-29-w$row'));
      expect(high, findsOneWidget);
      for (final bar in _bars(tester)) {
        expect(tester.getRect(bar).top, greaterThanOrEqualTo(tester.getRect(high).top));
      }
      // 不静默吞掉，也不再是行尾一句计数
      expect(find.textContaining('另有'), findsNothing);
      expect(find.textContaining('未显示'), findsNothing);
      // 只画得下前几条：这一行里没有十条齐上
      expect(_allBars().evaluate().length, lessThan(10));
      expect(_allBars().evaluate().length, greaterThan(0));
      // 但要看得出还能往下拖：行的下沿压着一条渐隐边
      expect(find.byKey(ValueKey('lane-more-below-w$row')), findsOneWidget);
      expect(find.byKey(ValueKey('lane-more-above-w$row')), findsNothing);

      // 手指压住这一行往上拖，拖到底
      await tester.drag(find.byKey(rowKey), const Offset(0, -300));
      await tester.pump();

      // 末尾那几条现在看得到了，且落在这一行的框里（不是溢出到隔壁那一周）
      final shown = _allBars().evaluate().length;
      expect(shown, greaterThan(0));
      for (final bar in _bars(tester)) {
        final rect = tester.getRect(bar);
        expect(rect.top, greaterThanOrEqualTo(rowRect.top));
        expect(rect.bottom, lessThanOrEqualTo(rowRect.bottom));
      }
      // 拖到底：提示换到另一头，原来那一头撤掉（提示只在真的还有内容时挂着）
      expect(find.byKey(ValueKey('lane-more-below-w$row')), findsNothing);
      expect(find.byKey(ValueKey('lane-more-above-w$row')), findsOneWidget);

      // 纵向拖动没把轻点抢走：拖过之后点这一行里的日子，照旧进日视图
      await tester.tap(find.byKey(ValueKey('day-${dateText(today)}')));
      await tester.pumpAndSettle();
      expect(find.text('视图'), findsNothing);
      expect(
        find.text('${today.month} 月 ${today.day} 日 $todayName'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：月网格自上而下铺满，各周等分 —— 任务少的周不缩成一条', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final grid =
          tester.getRect(find.byKey(const ValueKey<String>('month-grid')));
      // 下沿贴着屏幕底，只留页面那 12 的边距：标题以下的高度全归网格
      expect(grid.bottom, closeTo(screen.height - 12, 1));
      // 也不再缩在上半屏：整块占掉屏幕的一大半（旧版按内容铺只有两百多高）
      expect(grid.height, greaterThan(screen.height * 0.6));
      // 月标题照旧在网格上头
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      expect(grid.top, greaterThan(screen.height * 0.1));

      // 各周等分：从第一行到最后一行一般高，一路排到网格下沿
      final lastRow = _weekRowOf(DateTime(now.year, now.month + 1, 0));
      final rowRects = <Rect>[
        for (var row = 0; row <= lastRow; row++)
          tester.getRect(
            find.byKey(ValueKey('week-${now.year}-${now.month}-$row')),
          ),
      ];
      expect(rowRects.length, lastRow + 1);
      for (final rect in rowRects) {
        expect(rect.height, closeTo(rowRects.first.height, 0.01));
        expect(rect.width, closeTo(rowRects.first.width, 0.01));
      }
      // 夹具里只有今天那一周有任务，其余是空的 —— 空的也一样高，且都高过
      // 「日号那一行 + 一条」那点高度（旧版空周就只有 34）
      expect(rowRects.first.height, greaterThan(60));
      expect(rowRects.last.bottom, closeTo(grid.bottom - 6, 1));
      for (var row = 1; row <= lastRow; row++) {
        expect(rowRects[row].top, closeTo(rowRects[row - 1].bottom, 0.01));
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：六周的月份是六等分，铺满的高度与五周时一样', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      // 往前翻，翻到一个六行的月份为止 —— 一年之内必有一个。
      var month = DateTime(now.year, now.month, 1);
      int rowsOf(DateTime m) => _weekRowOf(DateTime(m.year, m.month + 1, 0)) + 1;
      for (var i = 0; i < 12 && rowsOf(month) != 6; i++) {
        await tester.tap(find.byTooltip('上个月'));
        await tester.pumpAndSettle();
        month = DateTime(month.year, month.month - 1, 1);
      }
      expect(rowsOf(month), 6, reason: '往前翻一年也没翻到六行的月份');

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final grid =
          tester.getRect(find.byKey(const ValueKey<String>('month-grid')));
      // 铺满的高度与行数无关：六周的月份也贴着屏幕底
      expect(grid.bottom, closeTo(screen.height - 12, 1));

      // 六行平分：一样高、一路排到网格下沿
      final rowRects = <Rect>[
        for (var row = 0; row < 6; row++)
          tester.getRect(
            find.byKey(ValueKey('week-${month.year}-${month.month}-$row')),
          ),
      ];
      for (final rect in rowRects) {
        expect(rect.height, closeTo(rowRects.first.height, 0.01));
      }
      expect(rowRects.first.height, greaterThan(60));
      expect(rowRects.last.bottom, closeTo(grid.bottom - 6, 1));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：点某一日即进该日的日视图', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      await tester.tap(find.byKey(ValueKey('day-${dateText(otherDay)}')));
      await tester.pumpAndSettle();

      // 月视图整页退出，进的是那一天的日视图
      expect(find.text('视图'), findsNothing);
      expect(
        find.text(
          '${otherDay.month} 月 ${otherDay.day} 日 '
          '${weekdayNameOf(otherDay)}',
        ),
        findsOneWidget,
      );
      // 那一天没有任务（夹具里只有今天有）
      expect(find.text('这一天没有任务'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：点今天进今天那一日的日视图，任务在里面', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      await tester.tap(find.byKey(ValueKey('day-${dateText(today)}')));
      await tester.pumpAndSettle();

      expect(find.text('视图'), findsNothing);
      expect(find.text('${today.month} 月 ${today.day} 日 $todayName'),
          findsOneWidget);
      expect(find.textContaining('共 1 项任务'), findsOneWidget);
      expect(find.text('容器镜像归属改造'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：翻月换的是整月网格，回到本月回到当月', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());

      await tester.tap(find.byTooltip('下个月'));
      await tester.pumpAndSettle();
      final next = DateTime(today.year, today.month + 1, 1);
      expect(
        find.text('${next.year}.${next.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      // 新月份的整月网格已铺开：1 号与月末都在
      expect(find.byKey(ValueKey('day-${dateText(next)}')), findsOneWidget);
      final nextLast = DateTime(next.year, next.month + 1, 0).day;
      expect(
        find.byKey(
          ValueKey('day-${dateText(DateTime(next.year, next.month, nextLast))}'),
        ),
        findsOneWidget,
      );
      // 上个月的格子已经不在
      expect(find.byKey(ValueKey('day-${dateText(today)}')), findsNothing);

      await tester.tap(find.text('回到本月'));
      await tester.pumpAndSettle();
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('day-${dateText(today)}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('视图：取数失败不白屏，给重试', (tester) async {
    final handler = fieldHandler(
      overrides: {
        'GET /api/tasks/calendar': (
          500,
          {
            'success': false,
            'error': {'message': '服务端开小差了'},
          }
        ),
      },
    );

    await runWithApi(handler, (session) async {
      await pumpPage(tester, session, const FieldCalendarPage());
      expect(find.text('重试'), findsOneWidget);
      expect(find.text('服务端开小差了'), findsOneWidget);
      // 月标题与整月网格照常在那儿 —— 网格不靠数据也能铺出来
      expect(
        find.text('${now.year}.${now.month.toString().padLeft(2, '0')}'),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('day-${dateText(today)}')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('我的：头像、标识、职称、统计与绿墙都在', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      await pumpPage(tester, session, const FieldProfilePage());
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

      // 绿墙：只画手机宽度放得下的最近那一段，不再是一整年
      expect(find.text('活跃度'), findsOneWidget);
      expect(find.textContaining('近 '), findsOneWidget); // 范围随宽度算出来
      final cells = _heatCells(tester);
      expect(cells, lessThan(365)); // 不是一年了
      expect(cells, greaterThanOrEqualTo(28)); // 也不是只剩一两周
      // 左端落在整周上：不足一周的只有右端（本周还没过完）
      expect((cells - today.weekday) % 7, 0);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('我的：绿墙按宽度定铺几周，机器越窄铺得越少，且不横向滚', (tester) async {
    await runWithApi(fieldHandler(), (session) async {
      // 400 逻辑像素宽
      await pumpPage(
        tester,
        session,
        const FieldProfilePage(),
        size: const Size(1200, 2070),
      );
      expect(tester.takeException(), isNull);
      final wide = _heatCells(tester);

      // 320 逻辑像素宽：同一份数据，能铺的周数跟着少
      await pumpPage(
        tester,
        session,
        const FieldProfilePage(),
        size: const Size(960, 2070),
      );
      expect(tester.takeException(), isNull);
      final narrow = _heatCells(tester);

      expect(narrow, lessThan(wide));
      expect((wide - today.weekday) % 7, 0);
      expect((narrow - today.weekday) % 7, 0);

      // 宽到能铺下整整一年：封顶在数据覆盖的范围内，一天不多画
      await pumpPage(
        tester,
        session,
        const FieldProfilePage(),
        size: const Size(4800, 2070),
      );
      expect(tester.takeException(), isNull);
      expect(_heatCells(tester), 365); // 夹具正好给了 365 天

      // 最右一列是本周，今天那一格就在墙里（夹具里今天 5 条）
      expect(
        find.byWidgetPredicate(
          (w) => w is Tooltip && w.message == '${dateText(today)}：5 条',
        ),
        findsOneWidget,
      );

      // 放不下不是靠拖动解决：墙里没有可滚的东西
      final wall = find.byKey(const ValueKey<String>('heatmap'));
      expect(wall, findsOneWidget);
      expect(
        find.descendant(of: wall, matching: find.byType(Scrollable)),
        findsNothing,
      );
      // 图例照旧在
      expect(find.text('少'), findsOneWidget);
      expect(find.text('多'), findsOneWidget);
    });
  });

  testWidgets('我的：改个人信息落库后回到本页即刻可见', (tester) async {
    final seen = <String>[];
    await runWithApi(
      fieldHandler(onCall: (m, p, b) => seen.add('$m $p $b')),
      (session) async {
        await pumpPage(tester, session, const FieldProfilePage());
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
    await runWithApi(handler, (session) async {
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

/// 一条放不下的任务名：五十来个汉字，主页那块格子（约 380 宽）差得远。
/// 用来验「放不下时才有提示、拖到底就撤掉」—— 夹具里那条名字只占格子一小半，
/// 永远验不到这一面。
const String _longName =
    '容器镜像归属改造，连带镜像名回落、快照边界复核、权限口径统一与旧快照清理一并走完再收口，另附件说明同批';

/// 某一行任务名外面那层横拖壳（共用件 `DragStrip`）。
Finder _taskNameStrip(int taskId) => find.descendant(
      of: find.byKey(ValueKey<String>('task-$taskId')),
      matching: find.byType(DragStrip),
    );

/// 「右边还压着内容」那层渐隐。
///
/// 按共用件挂的那个键认，不按「一个带渐变的 Container」去猜 —— 后者换一种画法
/// 就认不出了，而「提示只在真的还有内容时挂着」正是最该被钉住的一条。
Finder _moreHintOf(Finder strip) =>
    find.descendant(of: strip, matching: find.byKey(const ValueKey<String>('drag-more')));

/// 横拖壳里那个滚动位置 —— 用例按它算「还剩多少没拖到」，好把「拖到底」这件事
/// 说清楚，而不是写死一个刚好够长的距离。
ScrollPosition _stripScroll(WidgetTester tester, Finder strip) => tester
    .state<ScrollableState>(
      find.descendant(of: strip, matching: find.byType(Scrollable)),
    )
    .position;

/// 月网格的表头：一…日，周一起 —— 与草图一致。
const List<String> _weekdayChars = ['一', '二', '三', '四', '五', '六', '日'];

/// 主页四格的稳定标识（见 home_page.dart 的 `_Panel.panelKey`）。
const List<String> _panelKeys = [
  'dispatchedHigh',
  'dispatchedLow',
  'createdHigh',
  'createdLow',
];

/// 夹具里那条任务的真实起止（见 support/field_server.dart 的 `task()`）——
/// 每一条任务用的都是这两个时刻。
final DateTime _fixtureStart = DateTime(2026, 9, 1);
final DateTime _fixtureEnd = DateTime(2026, 9, 30);

/// 夹具那条任务在 [month] 这个月里应当被切成几段条：跨几周就几段。
///
/// 与 calendar_page.dart 里的裁切规则是同一套 —— 这里重写一遍是刻意的：
/// 若实现哪天改了裁切或干脆不按真实起止画（例如只画它在桶里的那一天），
/// 条数与下面的列对位就会对不上，用例变红。
int _fixtureSegments(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final start = _fixtureStart.isBefore(first) ? first : _fixtureStart;
  final end = _fixtureEnd.isAfter(last) ? last : _fixtureEnd;
  if (start.isAfter(last) || end.isBefore(start)) return 0;
  return _weekRowOf(end) - _weekRowOf(start) + 1;
}

/// 某一天落在网格的第几行。行是整周切的，月初那几个补齐格也算在头一行里。
int _weekRowOf(DateTime date) {
  final leading = DateTime(date.year, date.month, 1).weekday - 1;
  return (leading + date.day - 1) ~/ 7;
}

/// 网格里当前渲染出来的全部任务条。
Finder _allBars() => find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('bar-'),
    );

/// 网格里每一根条对应的 Finder —— 量它们各自的纵向位置用。
Iterable<Finder> _bars(WidgetTester tester) => [
      for (final element in tester.allElements)
        if (element.widget is Container &&
            element.widget.key is ValueKey<String> &&
            (element.widget.key! as ValueKey<String>)
                .value
                .startsWith('bar-'))
          find.byKey(element.widget.key!),
    ];

/// 月网格里今天那一列的实心方块（32×32 圆角底）。
bool _isTodayBadge(Widget widget) {
  if (widget is! Container) return false;
  final decoration = widget.decoration;
  return widget.constraints?.maxWidth == 32 &&
      widget.constraints?.maxHeight == 32 &&
      decoration is BoxDecoration &&
      decoration.color != null;
}

/// 绿墙上当前画出来的格子数。只认 Tooltip 这一层，不数它里面那个
/// RawTooltip —— 一个格子算一格。
int _heatCells(WidgetTester tester) =>
    find.byWidgetPredicate(_isHeatCell).evaluate().length;

/// 绿墙的一格：带「yyyy-MM-dd：N 条」提示的那个方块。
bool _isHeatCell(Widget widget) {
  if (widget is! Tooltip) return false;
  final message = widget.message ?? '';
  return message.endsWith(' 条') && message.contains('：');
}

/// 旧版月网格那个 5×5 的小圆点。已经不用了，留着是为了断言它确实不在 ——
/// 点了的位置现在被横条占着，「有一天有安排」这件事由条本身说。
bool _isDot(Widget widget) {
  if (widget is! Container) return false;
  final decoration = widget.decoration;
  return widget.constraints?.maxWidth == 5 &&
      widget.constraints?.maxHeight == 5 &&
      decoration is BoxDecoration &&
      decoration.shape == BoxShape.circle;
}
