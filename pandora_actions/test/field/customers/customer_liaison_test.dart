import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_sketch_border.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';
import 'package:pandora_actions/field/features/customer/customer_detail_controller.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/pages/field_customer_detail_page.dart';

import '../home/home_audit_support.dart';

typedef _LiaisonLoader = Future<CustomerPage<CustomerLiaison>> Function(
  int customerId,
  int page,
  int size,
);

typedef _LocateLoader = Future<CustomerLiaisonLocation> Function(
  int customerId,
  int liaisonId,
  int positionSize,
);

class _RecordingCanvas implements Canvas {
  final List<Path> paths = <Path>[];

  @override
  void drawPath(Path path, Paint paint) {
    if (paint.style == PaintingStyle.stroke) paths.add(path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Repository implements CustomerRepository {
  _Repository({
    required this.loadLiaisons,
    this.createLiaison,
    this.locateLiaison,
    this.reviewLiaison,
  });

  final _LiaisonLoader loadLiaisons;
  final _LocateLoader? locateLiaison;
  final Future<CustomerLiaison> Function(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  })?
  reviewLiaison;
  final Future<void> Function(
    int customerId,
    DateTime liaisonAt,
    String content,
  )?
  createLiaison;

  @override
  Future<CustomerView> loadCustomer(int id) async =>
      CustomerView(id: id, name: '客户 $id', type: CustomerType.personal);

  @override
  Future<CustomerPage<CustomerLiaison>> listCustomerLiaisons(
    int customerId, {
    required int page,
    required int size,
  }) => loadLiaisons(customerId, page, size);

  @override
  Future<void> createCustomerLiaison(
    int customerId, {
    required DateTime liaisonAt,
    required String content,
  }) {
    final create = createLiaison;
    if (create == null) return Future.error(UnimplementedError());
    return create(customerId, liaisonAt, content);
  }

  @override
  Future<CustomerLiaisonLocation> locateCustomerLiaison(
    int customerId,
    int liaisonId, {
    int positionSize = 20,
  }) {
    final locate = locateLiaison;
    if (locate == null) return Future.error(UnimplementedError());
    return locate(customerId, liaisonId, positionSize);
  }

  @override
  Future<CustomerLiaison> reviewCustomerLiaison(
    int customerId,
    int liaisonId, {
    required String decision,
    String? reviewComment,
  }) {
    final review = reviewLiaison;
    if (review == null) return Future.error(UnimplementedError());
    return review(
      customerId,
      liaisonId,
      decision: decision,
      reviewComment: reviewComment,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CustomerLiaison _liaison(
  int id, {
  int customerId = 1,
  int authorUserId = 7,
  String authorName = '王敏',
  String? content,
  DateTime? liaisonAt,
  CustomerLiaisonStatus status = CustomerLiaisonStatus.approved,
}) {
  final at = liaisonAt ?? DateTime(2026, 1, 2, 3, 4);
  return (
    id: id,
    customerId: customerId,
    authorUserId: authorUserId,
    authorName: authorName,
    liaisonAt: at,
    content: content ?? '对接内容 $id',
    status: status,
    reviewerUserId: status == CustomerLiaisonStatus.pending
        ? null
        : authorUserId,
    reviewedAt: status == CustomerLiaisonStatus.pending
        ? null
        : at.add(const Duration(minutes: 1)),
    reviewComment: null,
  );
}

CustomerPage<CustomerLiaison> _page(
  List<CustomerLiaison> items, {
  int page = 0,
  int size = 20,
  int? total,
}) => CustomerPage(
  items: items,
  page: page,
  size: size,
  total: total ?? items.length,
);

bool _isAccessDenied(Object failure) =>
    failure is AppFailure && failure.kind == FailureKind.forbidden;

Future<CustomerDetailController> _pumpDetail(
  WidgetTester tester,
  _Repository repository, {
  int customerId = 1,
  int? liaisonId,
  bool settle = true,
  ThemeData? theme,
  bool isFounder = false,
}) async {
  final controller = CustomerDetailController(
    repository,
    isAccessDenied: _isAccessDenied,
  );
  addTearDown(controller.dispose);
  await controller.open(customerId, isFounder: isFounder);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: FieldCustomerDetailPage(
        controller: controller,
        onBack: () {},
        liaisonId: liaisonId,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return controller;
}

Finder _row(int id) => find.byKey(ValueKey('liaison-row-$id'));

Finder _content(int id) => find.byKey(ValueKey('liaison-content-$id'));

Finder _author(int id) => find.byKey(ValueKey('liaison-author-$id'));

Finder _time(int id) => find.byKey(ValueKey('liaison-time-$id'));

Finder _dateNode(String date) =>
    find.byKey(ValueKey('liaison-date-node-$date'));

Finder _dateLabel(String date) =>
    find.byKey(ValueKey('liaison-date-label-$date'));

Finder _dateNodes() => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith('liaison-date-node-');
});

Finder _axisFull(int id) => find.byKey(ValueKey('liaison-axis-full-$id'));

Finder _axisAbove(int id) => find.byKey(ValueKey('liaison-axis-above-$id'));

Finder _axisBelow(int id) => find.byKey(ValueKey('liaison-axis-below-$id'));

Future<void> _scrollIntoView(WidgetTester tester, Finder finder) async {
  final viewportHeight =
      tester.view.physicalSize.height / tester.view.devicePixelRatio;
  for (var attempt = 0; attempt < 30; attempt++) {
    final rect = tester.getRect(finder);
    if (rect.top >= 0 && rect.bottom <= viewportHeight) return;
    await tester.drag(
      find.byType(ListView),
      Offset(0, rect.top < 0 ? 300 : -300),
    );
    await tester.pump();
  }
  fail('无法滚动到目标：$finder');
}

void _useNarrowTallViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1600);
  addTearDown(tester.view.reset);
}

void _expectNodeAlignedWithHeader(WidgetTester tester, String date, int id) {
  final node = tester.getCenter(_dateNode(date));
  final header = tester.getRect(_time(id));
  expect(
    node.dy,
    inInclusiveRange(header.top - 4, header.bottom + 4),
    reason: '$date 的节点应对齐 $id 的时间/作者头部',
  );
}

void _expectDateNodeOnAxis(WidgetTester tester, String date, int id) {
  final label = tester.getRect(_dateLabel(date));
  final above = tester.getRect(_axisAbove(id));
  final below = tester.getRect(_axisBelow(id));
  expect(
    label.center.dx,
    closeTo(above.center.dx, 0.5),
    reason: '日期文字水平中心应与竖轴重合',
  );
  expect(label.center.dx, closeTo(below.center.dx, 0.5));
  expect(above.bottom, lessThanOrEqualTo(label.top), reason: '日期文字上方不得被竖线穿过');
  expect(
    below.top,
    greaterThanOrEqualTo(label.bottom),
    reason: '日期文字下方不得被竖线穿过',
  );
}

void _expectCompactRailAndWideCard(WidgetTester tester, int id, String date) {
  final card = tester.getRect(_row(id));
  expect(card.left, closeTo(84, 1), reason: '64px 左栏 + 4px 间距应使卡片左移');
  expect(card.width, greaterThanOrEqualTo(285), reason: '右侧正文至少增宽 20px');
  expect(tester.getSize(_dateNode(date)).width, 64);
}

Path _paintTicketShape(CheerfulCardShape shape, Rect rect) {
  final canvas = _RecordingCanvas();
  shape.paint(canvas, rect, textDirection: TextDirection.ltr);
  expect(canvas.paths, hasLength(1));
  return canvas.paths.single;
}

({double left, double right}) _ticketNotchYs(Path path, Rect rect) {
  Offset? left;
  Offset? right;
  for (final metric in path.computeMetrics()) {
    for (var distance = 0.0; distance <= metric.length; distance += 0.25) {
      final point = metric.getTangentForOffset(distance)?.position;
      if (point == null ||
          point.dy <= rect.top + 8 ||
          point.dy >= rect.bottom - 8) {
        continue;
      }
      if (point.dx < rect.center.dx) {
        if (left == null || point.dx > left.dx) left = point;
      } else if (point.dx > rect.center.dx) {
        if (right == null || point.dx < right.dx) right = point;
      }
    }
  }
  expect(left, isNotNull, reason: '实际绘制 path 应包含左侧缺口');
  expect(right, isNotNull, reason: '实际绘制 path 应包含右侧缺口');
  return (left: left!.dy, right: right!.dy);
}

void main() {
  testWidgets('时间轴定位 列表折叠与行内展开', (tester) async {
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async => _page([
        _liaison(
          1,
          authorUserId: 17,
          authorName: '王敏',
          content: '第一行\n第二行\n第三行',
          liaisonAt: DateTime(2026, 1, 2, 3, 4),
        ),
        _liaison(
          2,
          authorUserId: 18,
          authorName: '李倩',
          content: '另一条记录',
          liaisonAt: DateTime(2026, 1, 2, 3, 5),
        ),
      ]),
    );
    await _pumpDetail(tester, repository);

    expect(find.text('对接记录'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('对接记录')).dy,
      greaterThan(tester.getTopLeft(find.text('名称')).dy),
      reason: '对接记录位于客户详情现有内容之后',
    );
    expect(find.text('2026-01-02 03:04'), findsOneWidget);
    expect(tester.widget<Text>(_author(1)).data, '王敏');
    expect(tester.widget<Text>(_author(2)).data, '李倩');
    expect(tester.widget<Text>(_content(1)).maxLines, 2, reason: '折叠态只显示两行摘要');
    expect(tester.widget<Text>(_content(1)).data, '第一行\n第二行\n第三行');
    expect(tester.widget<Text>(_content(2)).maxLines, 2);

    await _scrollIntoView(tester, _row(1));
    await tester.tap(_row(1));
    await tester.pump();
    expect(
      tester.widget<Text>(_content(1)).maxLines,
      isNull,
      reason: '点击后行内展开完整正文',
    );
    expect(
      tester.widget<Text>(_content(1)).data,
      '第一行\n第二行\n第三行',
      reason: '展开仍保留完整纯文本',
    );
    expect(
      tester.widget<Text>(_content(2)).maxLines,
      2,
      reason: '只切换被点击行，其它行保持折叠',
    );
    expect(tester.widget<Text>(_author(1)).data, '王敏');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const ValueKey('liaison-create-entry')), findsOneWidget);
    expect(find.text('编辑'), findsNothing);
    expect(find.text('删除'), findsNothing);
    expect(find.text('导入'), findsNothing);

    await tester.tap(_row(1));
    await tester.pump();
    expect(tester.widget<Text>(_content(1)).maxLines, 2);
  });

  testWidgets('时间轴定位 分页、空态与失败', (tester) async {
    final calls = <(int, int, int)>[];
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async {
        calls.add((customerId, page, size));
        if (page == 0) {
          return _page([
            for (var id = 1; id <= 20; id++) _liaison(id),
          ], total: 21);
        }
        return _page([_liaison(21)], page: 1, total: 21);
      },
    );
    await _pumpDetail(tester, repository);
    expect(calls, [(1, 0, 20)]);
    final more = find.text('加载更多（共 21 条）');
    expect(more, findsOneWidget);
    await _scrollIntoView(tester, more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(calls.last, (1, 1, 20));
    expect(more, findsNothing);
    await _scrollIntoView(tester, find.text('对接内容 21'));
    expect(find.text('对接内容 20'), findsOneWidget);

    final empty = _Repository(loadLiaisons: (_, page, size) async => _page([]));
    await _pumpDetail(tester, empty);
    expect(find.text('暂无对接记录'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);

    final broken = _Repository(
      loadLiaisons: (_, page, size) async => throw StateError('offline'),
    );
    await _pumpDetail(tester, broken);
    expect(find.text('对接记录加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('暂无对接记录'), findsNothing);

    var failNext = true;
    final failing = _Repository(
      loadLiaisons: (customerId, page, size) async {
        if (page == 0) {
          return _page([
            for (var id = 1; id <= 20; id++) _liaison(id),
          ], total: 21);
        }
        if (failNext) {
          failNext = false;
          throw StateError('network unavailable');
        }
        return _page([_liaison(21)], page: 1, total: 21);
      },
    );
    await _pumpDetail(tester, failing);
    final failedMore = find.text('加载更多（共 21 条）');
    await _scrollIntoView(tester, failedMore);
    await tester.tap(failedMore);
    await tester.pumpAndSettle();
    expect(find.text('对接记录加载失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(find.text('对接内容 20'), findsOneWidget, reason: '失败不得清空已加载内容或当前客户');
    await _scrollIntoView(tester, find.text('重试'));
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('对接记录加载失败'), findsNothing);
    await _scrollIntoView(tester, find.text('对接内容 21'));
    expect(find.text('对接内容 21'), findsOneWidget);
  });

  testWidgets('时间轴定位 切换客户与失权隔离', (tester) async {
    final old = Completer<CustomerPage<CustomerLiaison>>();
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) {
        if (customerId == 1) return old.future;
        return Future.value(
          _page([_liaison(21, customerId: 2, content: '客户2记录')]),
        );
      },
    );
    final controller = await _pumpDetail(tester, repository, settle: false);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await controller.open(2, isFounder: false);
    await tester.pumpAndSettle();
    expect(find.text('客户2记录'), findsOneWidget);

    old.complete(_page([_liaison(1, content: '客户1旧记录')]));
    await tester.pumpAndSettle();
    expect(find.text('客户1旧记录'), findsNothing, reason: '旧客户的迟到响应不得追加到新客户');
    expect(find.text('客户2记录'), findsOneWidget);

    final denied = _Repository(
      loadLiaisons: (customerId, page, size) async {
        if (page == 0) {
          return _page([
            for (var id = 1; id <= 20; id++) _liaison(id),
          ], total: 21);
        }
        throw AppFailure.forbidden();
      },
    );
    await _pumpDetail(tester, denied);
    final more = find.text('加载更多（共 21 条）');
    await _scrollIntoView(tester, more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('对接内容 1'), findsNothing);
    expect(find.text('加载更多（共 21 条）'), findsNothing);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('时间轴定位 正文完整展示', (tester) async {
    final content = '<b>不是富文本</b>\n${'长正文' * 1200}\n结尾';
    final repository = _Repository(
      loadLiaisons: (_, page, size) async =>
          _page([_liaison(1, content: content)]),
    );
    await _pumpDetail(tester, repository);

    expect(tester.widget<Text>(_content(1)).maxLines, 2);
    await _scrollIntoView(tester, _row(1));
    await tester.tap(_row(1));
    await tester.pump();

    final expanded = tester.widget<Text>(_content(1));
    expect(expanded.maxLines, isNull);
    expect(expanded.data, content);
    expect(expanded.data, contains('<b>不是富文本</b>'));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('时间轴定位 作者姓名与历史作者展示', (tester) async {
    final longName = List.filled(64, '张').join();
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(
          1,
          authorUserId: 21,
          authorName: longName,
          content: '长姓名作者记录',
          liaisonAt: DateTime(2026, 1, 2, 3, 4),
        ),
        _liaison(
          2,
          authorUserId: 22,
          authorName: '已离职作者-李倩',
          content: '历史作者记录',
          liaisonAt: DateTime(2026, 1, 1, 9, 0),
        ),
      ]),
    );
    await _pumpDetail(tester, repository);

    expect(tester.widget<Text>(_author(1)).data, longName);
    expect(tester.widget<Text>(_author(1)).softWrap, isTrue);
    expect(tester.widget<Text>(_author(2)).data, '已离职作者-李倩');
    final rowRect = tester.getRect(_row(1));
    final authorRect = tester.getRect(_author(1));
    expect(authorRect.left, greaterThanOrEqualTo(rowRect.left));
    expect(authorRect.right, lessThanOrEqualTo(rowRect.right));
    expect(
      tester.getSize(_author(1)).height,
      greaterThan(20),
      reason: '64 字符合法姓名应在时间旁换行，不能单行溢出',
    );
    expect(tester.takeException(), isNull);

    await _scrollIntoView(tester, _row(1));
    await tester.tap(_row(1));
    await tester.pump();
    expect(tester.widget<Text>(_author(1)).data, longName);
    expect(tester.widget<Text>(_author(2)).data, '已离职作者-李倩');
    expect(tester.takeException(), isNull);
    expect(find.text('筛选'), findsNothing);
  });

  testWidgets('本地日期分组与最近到最久远、跨 UTC 日边界', (tester) async {
    _useNarrowTallViewport(tester);
    final lateNight = DateTime(2026, 3, 4, 0, 30);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(1, liaisonAt: lateNight.toUtc(), content: '本地凌晨记录'),
        _liaison(
          2,
          liaisonAt: DateTime(2026, 3, 2, 10).toUtc(),
          content: '前天记录',
        ),
        _liaison(
          3,
          liaisonAt: DateTime(2026, 3, 1, 9).toUtc(),
          content: '更早记录',
        ),
      ]),
    );
    await _pumpDetail(tester, repository);

    expect(_dateNodes(), findsNWidgets(3));
    expect(_dateNode('2026-03-04'), findsOneWidget);
    expect(_dateNode('2026-03-03'), findsNothing);
    expect(_dateNode('2026-03-02'), findsOneWidget);
    expect(_dateNode('2026-03-01'), findsOneWidget);
    expect(
      tester.getTopLeft(_dateNode('2026-03-04')).dy,
      lessThan(tester.getTopLeft(_dateNode('2026-03-02')).dy),
      reason: '日期节点按最近到最久远排列',
    );
    expect(
      tester.getTopLeft(_dateNode('2026-03-02')).dy,
      lessThan(tester.getTopLeft(_dateNode('2026-03-01')).dy),
    );
    if (lateNight.timeZoneOffset > Duration.zero) {
      expect(
        lateNight.toUtc().day,
        isNot(lateNight.day),
        reason: '本条样例的 UTC 日期与设备本地日期应不同',
      );
    }
  });

  testWidgets('空日期不补节点', (tester) async {
    _useNarrowTallViewport(tester);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(1, liaisonAt: DateTime(2026, 3, 3, 10)),
        _liaison(2, liaisonAt: DateTime(2026, 3, 1, 10)),
      ]),
    );
    await _pumpDetail(tester, repository);

    expect(_dateNodes(), findsNWidgets(2));
    expect(_dateNode('2026-03-02'), findsNothing);
    expect(_dateLabel('2026-03-02'), findsNothing);

    final empty = _Repository(loadLiaisons: (_, page, size) async => _page([]));
    await _pumpDetail(tester, empty);
    expect(_dateNodes(), findsNothing);
    expect(_dateLabel('2026-03-01'), findsNothing);
    expect(find.text('暂无对接记录'), findsOneWidget);
  });

  testWidgets('时间轴定位 左侧日期时间轴与同日合并', (tester) async {
    _useNarrowTallViewport(tester);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(
          1,
          content: '第一行\n第二行\n第三行\n第四行',
          liaisonAt: DateTime(2026, 5, 10, 11),
        ),
        _liaison(2, liaisonAt: DateTime(2026, 5, 10, 10)),
        _liaison(3, liaisonAt: DateTime(2026, 5, 10, 9)),
        _liaison(4, liaisonAt: DateTime(2026, 5, 9, 18)),
      ]),
    );
    await _pumpDetail(tester, repository);

    expect(_dateNode('2026-05-10'), findsOneWidget);
    expect(_dateLabel('2026-05-10'), findsOneWidget);
    expect(_dateNode('2026-05-09'), findsOneWidget);
    _expectNodeAlignedWithHeader(tester, '2026-05-10', 1);
    _expectDateNodeOnAxis(tester, '2026-05-10', 1);
    _expectCompactRailAndWideCard(tester, 1, '2026-05-10');
    expect(
      (tester.getCenter(_dateNode('2026-05-10')).dy -
              tester.getCenter(_time(1)).dy)
          .abs(),
      lessThanOrEqualTo(4),
      reason: '节点应落在同日最上方一条，而不是末条',
    );

    await tester.tap(_row(1));
    await tester.pumpAndSettle();
    _expectNodeAlignedWithHeader(tester, '2026-05-10', 1);
    _expectDateNodeOnAxis(tester, '2026-05-10', 1);
    expect(_dateNode('2026-05-10'), findsOneWidget);
  });

  testWidgets('同日跨页合并且失败与展开不错位', (tester) async {
    _useNarrowTallViewport(tester);
    var attempts = 0;
    final base = DateTime(2026, 6, 1, 12);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async {
        if (page == 0) {
          return _page([
            for (var index = 0; index < 20; index++)
              _liaison(
                index + 1,
                liaisonAt: base.subtract(Duration(minutes: index)),
                content: '分页记录 ${index + 1}',
              ),
          ], total: 23);
        }
        attempts++;
        if (attempts == 1) {
          throw StateError('page unavailable');
        }
        return _page(
          [
            _liaison(21, liaisonAt: DateTime(2026, 6, 1, 7)),
            _liaison(22, liaisonAt: DateTime(2026, 6, 1, 6, 30)),
            _liaison(23, liaisonAt: DateTime(2026, 5, 31, 18)),
          ],
          page: 1,
          total: 23,
        );
      },
    );
    await _pumpDetail(tester, repository);

    expect(_dateNodes(), findsOneWidget);
    await _scrollIntoView(tester, _dateNode('2026-06-01'));
    _expectNodeAlignedWithHeader(tester, '2026-06-01', 1);

    final more = find.text('加载更多（共 23 条）');
    await _scrollIntoView(tester, more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('对接记录加载失败'), findsOneWidget);
    expect(_dateNodes(), findsOneWidget, reason: '失败必须保留已加载的日期节点');
    _expectNodeAlignedWithHeader(tester, '2026-06-01', 1);

    await _scrollIntoView(tester, find.text('重试'));
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('对接记录加载失败'), findsNothing);
    expect(find.text('加载更多（共 23 条）'), findsNothing);
    expect(_dateNodes(), findsNWidgets(2));
    expect(_dateNode('2026-06-01'), findsOneWidget);
    expect(_dateNode('2026-05-31'), findsOneWidget);
    await _scrollIntoView(tester, _dateNode('2026-06-01'));
    _expectNodeAlignedWithHeader(tester, '2026-06-01', 1);

    await _scrollIntoView(tester, _row(21));
    await tester.tap(_row(21));
    await tester.pumpAndSettle();
    await _scrollIntoView(tester, _dateNode('2026-06-01'));
    expect(_dateNode('2026-06-01'), findsOneWidget);
    _expectNodeAlignedWithHeader(tester, '2026-06-01', 1);
  });

  testWidgets('真实中文字体下完整日期不截断', (tester) async {
    await tester.runAsync(loadEmbeddedHomeFont);
    _useNarrowTallViewport(tester);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async =>
          _page([_liaison(1, liaisonAt: DateTime(2026, 3, 12, 11))]),
    );
    await _pumpDetail(tester, repository, theme: AppTheme.light());

    const date = '2026-03-12';
    final dateFinder = _dateLabel(date);
    expect(dateFinder, findsOneWidget);
    final label = tester.widget<Text>(dateFinder);
    final context = tester.element(dateFinder);
    final painter = TextPainter(
      text: TextSpan(text: date, style: label.style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final paragraph = tester.renderObject<RenderParagraph>(dateFinder);
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '内嵌中文字体实际排版不得截断 yyyy-MM-dd',
    );
    expect(
      paragraph.size.width,
      greaterThanOrEqualTo(painter.width - 0.5),
      reason: '日期文本必须有足够宽度完整排下',
    );
    final dateRect = tester.getRect(dateFinder);
    final cardRect = tester.getRect(_row(1));
    expect(
      dateRect.right,
      lessThanOrEqualTo(cardRect.left),
      reason: '完整日期不得盖住正文卡片',
    );
    expect(dateRect.width, lessThanOrEqualTo(64));
    _expectDateNodeOnAxis(tester, date, 1);
    _expectCompactRailAndWideCard(tester, 1, date);
  });

  testWidgets('时间轴浅色细线与深色主题', (tester) async {
    _useNarrowTallViewport(tester);
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(1, liaisonAt: DateTime(2026, 4, 1, 10)),
        _liaison(2, liaisonAt: DateTime(2026, 4, 1, 9)),
      ]),
    );
    await _pumpDetail(tester, repository, theme: AppTheme.light());

    final lightContext = tester.element(_axisFull(2));
    final lightTheme = Theme.of(lightContext);
    final lightAxis = tester.widget<ColoredBox>(_axisFull(2));
    expect(tester.getSize(_axisFull(2)).width, 1);
    expect(lightAxis.color, lightTheme.colorScheme.outlineVariant);
    final label = tester.widget<Text>(_dateLabel('2026-04-01'));
    expect(label.style?.color, lightTheme.colorScheme.outlineVariant);
    final labelSize =
        label.style?.fontSize ?? lightTheme.textTheme.labelSmall!.fontSize!;
    final bodySize = lightTheme.textTheme.bodyMedium!.fontSize!;
    expect(labelSize, lessThanOrEqualTo(bodySize));
    expect(lightAxis.color, isNot(lightTheme.colorScheme.primary));
    expect(lightAxis.color, isNot(lightTheme.colorScheme.secondary));
    expect(lightAxis.color, isNot(lightTheme.colorScheme.error));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('liaison-timeline-1')),
        matching: find.byType(AnimatedContainer),
      ),
      findsNothing,
    );
    _expectDateNodeOnAxis(tester, '2026-04-01', 1);
    _expectCompactRailAndWideCard(tester, 1, '2026-04-01');
    final lightColor = lightAxis.color;

    await _pumpDetail(tester, repository, theme: AppTheme.dark());
    final darkContext = tester.element(_axisFull(2));
    final darkTheme = Theme.of(darkContext);
    final darkAxis = tester.widget<ColoredBox>(_axisFull(2));
    expect(tester.getSize(_axisFull(2)).width, 1);
    expect(darkAxis.color, darkTheme.colorScheme.outlineVariant);
    expect(darkAxis.color, isNot(lightColor));
    final darkLabel = tester.widget<Text>(_dateLabel('2026-04-01'));
    expect(darkLabel.style?.color, darkTheme.colorScheme.outlineVariant);
    final darkLabelSize =
        darkLabel.style?.fontSize ?? darkTheme.textTheme.labelSmall!.fontSize!;
    expect(
      darkLabelSize,
      lessThanOrEqualTo(darkTheme.textTheme.bodyMedium!.fontSize!),
    );
    _expectDateNodeOnAxis(tester, '2026-04-01', 1);
  });

  testWidgets('时间轴定位 对接卡片缺口固定顶部', (tester) async {
    _useNarrowTallViewport(tester);
    final longName = List.filled(64, '张').join();
    final repository = _Repository(
      loadLiaisons: (_, page, size) async => _page([
        _liaison(
          1,
          authorUserId: 31,
          authorName: longName,
          content: '第一行\n第二行\n第三行\n第四行',
          liaisonAt: DateTime(2026, 7, 1, 10),
        ),
      ]),
    );
    await _pumpDetail(
      tester,
      repository,
      theme: FieldVisualStyle.cheerful.theme(Brightness.light),
    );

    const date = '2026-07-01';
    final card = tester.widget<Card>(
      find.byKey(const ValueKey('liaison-card-1')),
    );
    final shape = card.shape;
    expect(shape, isA<CheerfulCardShape>());
    final liaisonShape = shape! as CheerfulCardShape;
    expect(liaisonShape.gapOffset, 21);

    void expectGapAligned(Rect rect) {
      final path = _paintTicketShape(liaisonShape, rect);
      final notches = _ticketNotchYs(path, rect);
      final dateY = tester.getCenter(_dateLabel(date)).dy;
      expect(notches.left, closeTo(rect.top + 21, 1));
      expect(notches.right, closeTo(rect.top + 21, 1));
      expect(notches.left, closeTo(dateY, 1));
      expect(notches.right, closeTo(dateY, 1));
      expect(
        (notches.left - rect.center.dy).abs(),
        greaterThan(5),
        reason: '缺口不得随卡片高度居中',
      );
    }

    final collapsedRect = tester.getRect(_row(1));
    expectGapAligned(collapsedRect);

    await tester.tap(_row(1));
    await tester.pumpAndSettle();
    final expandedRect = tester.getRect(_row(1));
    expect(expandedRect.height, greaterThan(collapsedRect.height));
    expectGapAligned(expandedRect);

    for (final variant in <CheerfulCardShape>[
      liaisonShape.copyWith(gapOffset: 21),
      liaisonShape.scale(1),
    ]) {
      final path = _paintTicketShape(variant, expandedRect);
      final notches = _ticketNotchYs(path, expandedRect);
      expect(notches.left, closeTo(expandedRect.top + 21, 1));
      expect(notches.right, closeTo(expandedRect.top + 21, 1));
    }

    final defaultShape = CheerfulCardShape(
      side: const BorderSide(color: Colors.black),
      borderRadius: BorderRadius.circular(12),
    );
    expect(defaultShape.gapOffset, isNull);
    final defaultRect = const Rect.fromLTWH(0, 0, 300, 120);
    final defaultNotches = _ticketNotchYs(
      _paintTicketShape(defaultShape, defaultRect),
      defaultRect,
    );
    expect(defaultNotches.left, closeTo(defaultRect.center.dy, 1));
    expect(defaultNotches.right, closeTo(defaultRect.center.dy, 1));

    final themeShape = Theme.of(tester.element(find.text('对接记录')))
        .cardTheme
        .shape;
    expect(themeShape, isA<CheerfulCardShape>());
    expect((themeShape! as CheerfulCardShape).gapOffset, isNull);
  });

  testWidgets('新增对接：能查看客户者均可见入口、静态校验并成功刷新', (tester) async {
    final createCalls = <(int, DateTime, String)>[];
    var created = false;
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async => created
          ? _page([_liaison(1, content: '已有记录'), _liaison(2, content: '新记录')])
          : _page([_liaison(1, content: '已有记录')]),
      createLiaison: (customerId, liaisonAt, content) async {
        createCalls.add((customerId, liaisonAt, content));
        created = true;
      },
    );
    await _pumpDetail(tester, repository);
    // 非创始人（isFounder: false）仍能看到新增入口。
    expect(find.byKey(const ValueKey('liaison-create-entry')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('liaison-create-entry')));
    await tester.pumpAndSettle();
    expect(find.text('新增对接'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-create-at')), findsOneWidget);

    // 空正文被静态校验拦截，不触发写请求。
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pump();
    expect(find.text('不能为空'), findsOneWidget);
    expect(createCalls, isEmpty);

    // 超长正文按码点拦截。
    await tester.enterText(
      find.byKey(const ValueKey('liaison-create-content')),
      List.filled(4001, '中').join(),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pump();
    expect(find.text('最多输入 4000 个字符'), findsOneWidget);
    expect(createCalls, isEmpty);

    // 合法正文：trim 后提交，成功后关闭弹窗并刷新首屏时间轴。
    await tester.enterText(
      find.byKey(const ValueKey('liaison-create-content')),
      '  新对接内容  ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pumpAndSettle();

    expect(createCalls, hasLength(1));
    expect(createCalls.single.$1, 1);
    expect(createCalls.single.$2, isA<DateTime>());
    expect(createCalls.single.$2.isUtc, isTrue, reason: '提交的是业务墙钟换算后的 UTC 瞬时');
    expect(createCalls.single.$3, '新对接内容');
    expect(find.text('新增对接'), findsNothing);
    expect(find.text('新记录'), findsOneWidget);
  });

  for (final isFounder in [false, true]) {
    testWidgets(isFounder ? '创始人新增按免审查通过' : '非创始人新增后显示待审', (tester) async {
      final expected = isFounder
          ? CustomerLiaisonStatus.approved
          : CustomerLiaisonStatus.pending;
      var created = false;
      final repository = _Repository(
        loadLiaisons: (_, _, _) async => _page(
          created ? [_liaison(8, status: expected, content: '本次新增正文')] : [],
        ),
        createLiaison: (_, _, content) async {
          expect(content, '本次新增正文');
          created = true;
        },
      );
      await _pumpDetail(tester, repository, isFounder: isFounder);
      await tester.tap(find.byKey(const ValueKey('liaison-create-entry')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('liaison-create-content')),
        '本次新增正文',
      );
      await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
      await tester.pumpAndSettle();
      expect(created, isTrue);
      expect(find.text('新增对接'), findsNothing);
      final badge = find.byKey(const ValueKey('liaison-status-8'));
      expect(tester.widget<Text>(badge).data, expected.label);
    });
  }

  testWidgets('状态与可见集合', (tester) async {
    final statuses = CustomerLiaisonStatus.values;
    final repository = _Repository(
      loadLiaisons: (_, _, _) async => _page([
        for (var index = 0; index < statuses.length; index++)
          _liaison(index + 1, status: statuses[index]),
      ]),
    );
    await _pumpDetail(tester, repository, isFounder: true);
    for (var index = 0; index < statuses.length; index++) {
      final badge = find.byKey(ValueKey('liaison-status-${index + 1}'));
      expect(tester.widget<Text>(badge).data, statuses[index].label);
    }
  });

  testWidgets('新增对接失败保留草稿并提示', (tester) async {
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async => _page([_liaison(1)]),
      createLiaison: (customerId, liaisonAt, content) async =>
          throw StateError('offline'),
    );
    await _pumpDetail(tester, repository);
    await tester.tap(find.byKey(const ValueKey('liaison-create-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('liaison-create-content')),
      '待保存内容',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pumpAndSettle();

    expect(find.text('新增对接'), findsOneWidget, reason: '失败不得关闭弹窗');
    expect(find.text('新增对接失败，请重试'), findsOneWidget);
    final editable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('liaison-create-content')),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.controller.text, '待保存内容', reason: '失败须保留草稿');
  });

  testWidgets('新增对接失权后关闭弹窗并标记权限失效', (tester) async {
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async => _page([_liaison(1)]),
      createLiaison: (customerId, liaisonAt, content) async =>
          throw AppFailure.forbidden(),
    );
    await _pumpDetail(tester, repository);
    await tester.tap(find.byKey(const ValueKey('liaison-create-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('liaison-create-content')),
      '越权内容',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pumpAndSettle();

    expect(find.text('新增对接'), findsNothing);
    expect(find.text('客户访问权限已失效'), findsOneWidget);
  });

  testWidgets('新增对接同客户换账号后弹窗失效且迟到结果不污染', (tester) async {
    final gate = Completer<void>();
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async =>
          _page([_liaison(1, content: '客户1记录')]),
      createLiaison: (customerId, liaisonAt, content) => gate.future,
    );
    final controller = await _pumpDetail(tester, repository);
    await tester.tap(find.byKey(const ValueKey('liaison-create-entry')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('liaison-create-content')),
      '换账号前提交',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('liaison-create-save')));
    await tester.pump(); // 写请求挂起在 gate

    // 同客户换账号：customerId 不变但 generation 递增，弹窗必须据此失效。
    await controller.open(1, isFounder: false);
    await tester.pumpAndSettle();
    expect(find.text('新增对接'), findsOneWidget);
    expect(find.text('客户对接权限已失效'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-create-save')), findsNothing);

    // 迟到写完成：失效弹窗关闭，时间轴不得被旧代次结果污染。
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('新增对接'), findsNothing);
    expect(find.text('客户1记录'), findsOneWidget);
  });

  testWidgets('时间轴定位 定位只执行一次', (tester) async {
    _useNarrowTallViewport(tester);
    final records = <CustomerLiaison>[
      for (var id = 1; id <= 65; id++)
        _liaison(
          id,
          status: id == 42
              ? CustomerLiaisonStatus.pending
              : CustomerLiaisonStatus.approved,
          liaisonAt: DateTime(2026, 6, 1, 12).subtract(Duration(minutes: id)),
        ),
    ];
    var target = records[41];
    final locateCalls = <(int, int)>[];
    final listCalls = <(int, int)>[];
    var reviewCalls = 0;
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async {
        listCalls.add((page, size));
        return _page(
          records.skip(page * size).take(size).toList(),
          page: page,
          size: size,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        locateCalls.add((liaisonId, positionSize));
        return CustomerLiaisonLocation(
          liaison: target,
          positionPage: 2,
          positionIndex: 1,
        );
      },
      reviewLiaison:
          (customerId, liaisonId, {required decision, reviewComment}) async {
            reviewCalls++;
            target = _liaison(
              42,
              status: CustomerLiaisonStatus.approved,
              liaisonAt: DateTime(
                2026,
                6,
                1,
                12,
              ).subtract(const Duration(minutes: 42)),
              content: '对接内容 42',
            );
            return target;
          },
    );
    final controller = await _pumpDetail(
      tester,
      repository,
      liaisonId: 42,
      isFounder: true,
    );

    expect(locateCalls, [(42, 20)]);
    expect(listCalls, [(2, 20)]);
    expect(find.byKey(const ValueKey('liaison-focused-42')), findsNothing);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsOneWidget);
    expect(tester.widget<Text>(_content(42)).maxLines, isNull);
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-accept-42')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsNothing);

    await tester.tap(_row(42));
    await tester.pump();
    expect(tester.widget<Text>(_content(42)).maxLines, 2);

    await tester.tap(find.byKey(const ValueKey('liaison-accept-42')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-review-confirm')));
    await tester.pumpAndSettle();
    expect(reviewCalls, 1);
    expect(locateCalls, hasLength(1));
    expect(listCalls, hasLength(1));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('liaison-status-42'))).data,
      '已通过',
    );
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsNothing);
    expect(tester.widget<Text>(_content(42)).maxLines, 2);

    controller.notifyListeners();
    await tester.pump();
    expect(locateCalls, hasLength(1));
    expect(listCalls, hasLength(1));
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsNothing);

    locateCalls.clear();
    listCalls.clear();
    final normal = _Repository(
      loadLiaisons: (customerId, page, size) async {
        listCalls.add((page, size));
        return _page(
          records.skip(page * size).take(size).toList(),
          page: page,
          size: size,
          total: records.length,
        );
      },
    );
    await _pumpDetail(tester, normal);
    expect(listCalls, [(0, 20)]);
    expect(locateCalls, isEmpty);
    expect(find.byKey(const ValueKey('liaison-highlight-1')), findsNothing);
    expect(tester.widget<Text>(_content(1)).maxLines, 2);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('时间轴定位 资料编辑进出不重复定位并保留审核', (tester) async {
    _useNarrowTallViewport(tester);
    final records = <CustomerLiaison>[
      for (var id = 1; id <= 65; id++)
        _liaison(
          id,
          status: id == 42
              ? CustomerLiaisonStatus.pending
              : CustomerLiaisonStatus.approved,
          liaisonAt: DateTime(2026, 6, 1, 12).subtract(Duration(minutes: id)),
        ),
    ];
    final locateCalls = <(int, int)>[];
    final listCalls = <(int, int)>[];
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async {
        listCalls.add((page, size));
        return _page(
          records.skip(page * size).take(size).toList(),
          page: page,
          size: size,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        locateCalls.add((liaisonId, positionSize));
        return CustomerLiaisonLocation(
          liaison: records[41],
          positionPage: 2,
          positionIndex: 1,
        );
      },
      reviewLiaison:
          (customerId, liaisonId, {required decision, reviewComment}) async =>
              _liaison(
                42,
                status: CustomerLiaisonStatus.approved,
                liaisonAt: DateTime(
                  2026,
                  6,
                  1,
                  12,
                ).subtract(const Duration(minutes: 42)),
              ),
    );
    await _pumpDetail(tester, repository, liaisonId: 42, isFounder: true);
    expect(locateCalls, [(42, 20)]);
    expect(listCalls, [(2, 20)]);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsOneWidget);
    expect(tester.widget<Text>(_content(42)).maxLines, isNull);

    await tester.tap(find.text('资料编辑'));
    await tester.pumpAndSettle();
    expect(find.text('保存'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsNothing);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('资料编辑'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsOneWidget);
    expect(tester.widget<Text>(_content(42)).maxLines, isNull);
    expect(locateCalls, [(42, 20)], reason: '资料编辑进出不得重复定位');
    expect(listCalls, [(2, 20)], reason: '资料编辑进出不得重新加载目标页');

    await tester.tap(find.byKey(const ValueKey('liaison-accept-42')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('liaison-review-confirm')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('liaison-status-42'))).data,
      '已通过',
    );
    expect(locateCalls, [(42, 20)]);
    expect(listCalls, [(2, 20)]);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('时间轴定位 双向浏览相邻页', (tester) async {
    _useNarrowTallViewport(tester);
    final records = <CustomerLiaison>[
      for (var id = 1; id <= 65; id++)
        _liaison(
          id,
          liaisonAt: DateTime(2026, 6, 1, 12).subtract(Duration(minutes: id)),
        ),
    ];
    final calls = <(int, int)>[];
    var failPage1Once = true;
    final repository = _Repository(
      loadLiaisons: (customerId, page, size) async {
        calls.add((page, size));
        if (page == 1 && failPage1Once) {
          failPage1Once = false;
          throw AppFailure.network();
        }
        return _page(
          records.skip(page * size).take(size).toList(),
          page: page,
          size: size,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async =>
          CustomerLiaisonLocation(
            liaison: records[41],
            positionPage: 2,
            positionIndex: 1,
          ),
    );
    await _pumpDetail(tester, repository, liaisonId: 42);
    expect(calls, [(2, 20)]);

    await _scrollIntoView(
      tester,
      find.byKey(const ValueKey('liaison-load-newer')),
    );
    final anchorRow = find.byKey(const ValueKey('liaison-row-41'));
    await tester.tap(find.byKey(const ValueKey('liaison-load-newer')));
    await tester.pumpAndSettle();
    expect(find.text('加载更新失败，请重试'), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-row-41')), findsOneWidget);
    expect(calls, [(2, 20), (1, 20)]);
    final anchorTop = tester.getRect(anchorRow).top;

    await tester.tap(find.byKey(const ValueKey('liaison-newer-retry')));
    await tester.pumpAndSettle();
    expect(find.text('加载更新失败，请重试'), findsNothing);
    expect(calls, [(2, 20), (1, 20), (1, 20)]);
    expect(find.byKey(const ValueKey('liaison-row-21')), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-row-41')), findsOneWidget);
    expect(
      tester.getRect(anchorRow).top,
      closeTo(anchorTop, 2),
      reason: '向上补页后可见锚点不得跳动',
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('liaison-row-21'))).top,
      lessThan(tester.getRect(anchorRow).top),
    );
    expect(find.text('对接内容 41'), findsOneWidget, reason: '按 id 去重');

    await _scrollIntoView(
      tester,
      find.byKey(const ValueKey('liaison-load-newer')),
    );
    await tester.tap(find.byKey(const ValueKey('liaison-load-newer')));
    await tester.pumpAndSettle();
    expect(calls.last, (0, 20));
    expect(find.byKey(const ValueKey('liaison-load-newer')), findsNothing);

    final older = find.byKey(const ValueKey('liaison-load-older'));
    await _scrollIntoView(tester, older);
    await tester.tap(older);
    await tester.pumpAndSettle();
    expect(calls.last, (3, 20));
    expect(find.byKey(const ValueKey('liaison-row-65')), findsOneWidget);
    expect(find.byKey(const ValueKey('liaison-load-older')), findsNothing);
    expect(find.text('对接内容 21'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('时间轴定位 定位漂移与失效', (tester) async {
    _useNarrowTallViewport(tester);
    final records = <CustomerLiaison>[
      for (var id = 1; id <= 65; id++)
        _liaison(
          id,
          liaisonAt: DateTime(2026, 6, 1, 12).subtract(Duration(minutes: id)),
        ),
    ];

    // 1) 目标页不含目标 -> 最多重新定位一次并加载新页。
    var driftLocate = 0;
    final driftListCalls = <int>[];
    final drift = _Repository(
      loadLiaisons: (customerId, page, size) async {
        driftListCalls.add(page);
        if (page == 2) {
          return _page(
            records.skip(40).take(20).where((item) => item.id != 42).toList(),
            page: 2,
            total: records.length,
          );
        }
        return _page(
          [records[41], ...records.skip(21).take(19)],
          page: 1,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        driftLocate++;
        if (driftLocate == 1) {
          return CustomerLiaisonLocation(
            liaison: records[41],
            positionPage: 2,
            positionIndex: 1,
          );
        }
        return CustomerLiaisonLocation(
          liaison: records[41],
          positionPage: 1,
          positionIndex: 1,
        );
      },
    );
    await _pumpDetail(tester, drift, liaisonId: 42);
    expect(driftLocate, 2);
    expect(driftListCalls, [2, 1]);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsOneWidget);
    expect(tester.widget<Text>(_content(42)).maxLines, isNull);
    await tester.pump(const Duration(seconds: 3));

    // 2) 始终找不到 -> 提示无法定位并可返回最新页。
    var missingLocate = 0;
    final missingListCalls = <int>[];
    final missing = _Repository(
      loadLiaisons: (customerId, page, size) async {
        missingListCalls.add(page);
        if (page == 0) {
          return _page([records.first], total: 1, page: 0);
        }
        return _page(
          records.skip(40).take(20).where((item) => item.id != 42).toList(),
          page: page,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        missingLocate++;
        return CustomerLiaisonLocation(
          liaison: records[41],
          positionPage: 2,
          positionIndex: 1,
        );
      },
    );
    await _pumpDetail(tester, missing, liaisonId: 42);
    expect(missingLocate, 2);
    expect(missingListCalls, [2, 2]);
    expect(find.text('无法定位该对接记录'), findsOneWidget);
    expect(find.text('返回最新页'), findsOneWidget);
    expect(find.text('对接内容 42'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('liaison-return-latest')));
    await tester.pumpAndSettle();
    expect(missingListCalls, [2, 2, 0]);
    expect(find.byKey(const ValueKey('liaison-row-1')), findsOneWidget);

    // 3) 位置缺失 -> 不加载页面并提示无法定位。
    var missingPositionLocate = 0;
    final noPositionListCalls = <int>[];
    final noPosition = _Repository(
      loadLiaisons: (customerId, page, size) async {
        noPositionListCalls.add(page);
        return _page([records.first], total: 1);
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        missingPositionLocate++;
        return CustomerLiaisonLocation(liaison: records[41]);
      },
    );
    await _pumpDetail(tester, noPosition, liaisonId: 42);
    expect(missingPositionLocate, 1);
    expect(noPositionListCalls, isEmpty);
    expect(find.text('无法定位该对接记录'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('liaison-return-latest')));
    await tester.pumpAndSettle();
    expect(noPositionListCalls, [0]);

    // 4) 网络失败可手动重试。
    var failLocate = true;
    final retryListCalls = <int>[];
    final retry = _Repository(
      loadLiaisons: (customerId, page, size) async {
        retryListCalls.add(page);
        return _page(
          records.skip(40).take(20).toList(),
          page: 2,
          total: records.length,
        );
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        if (failLocate) throw AppFailure.network();
        return CustomerLiaisonLocation(
          liaison: records[41],
          positionPage: 2,
          positionIndex: 1,
        );
      },
    );
    await _pumpDetail(tester, retry, liaisonId: 42);
    expect(find.text('对接记录定位失败'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    failLocate = false;
    await tester.tap(find.byKey(const ValueKey('liaison-initial-retry')));
    await tester.pumpAndSettle();
    expect(retryListCalls, [2]);
    expect(find.byKey(const ValueKey('liaison-timeline-42')), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // 5) 失权清空详情，不展示目标或操作。
    final denied = _Repository(
      loadLiaisons: (customerId, page, size) async => _page([]),
      locateLiaison: (customerId, liaisonId, positionSize) async =>
          throw AppFailure.forbidden(),
    );
    final deniedController = await _pumpDetail(tester, denied, liaisonId: 42);
    expect(deniedController.accessLost, isTrue);
    expect(find.text('客户访问权限已失效'), findsOneWidget);
    expect(find.text('对接内容 42'), findsNothing);
    expect(find.byKey(const ValueKey('liaison-accept-42')), findsNothing);

    // 6) 切换客户后丢弃在途目标响应。
    final gate = Completer<CustomerLiaisonLocation>();
    final switching = _Repository(
      loadLiaisons: (customerId, page, size) async {
        if (customerId == 1) return gate.future.then((_) => _page([]));
        return _page([_liaison(201, customerId: 2, content: '客户2记录')]);
      },
      locateLiaison: (customerId, liaisonId, positionSize) async {
        if (customerId == 1) return gate.future;
        return CustomerLiaisonLocation(
          liaison: records[41],
          positionPage: 0,
          positionIndex: 0,
        );
      },
    );
    final switchController = await _pumpDetail(
      tester,
      switching,
      settle: false,
      liaisonId: 42,
    );
    await switchController.open(2, isFounder: false);
    await tester.pumpWidget(
      MaterialApp(
        home: FieldCustomerDetailPage(
          controller: switchController,
          onBack: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('客户2记录'), findsOneWidget);
    gate.complete(
      CustomerLiaisonLocation(
        liaison: records[41],
        positionPage: 0,
        positionIndex: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('客户2记录'), findsOneWidget);
    expect(find.text('对接内容 42'), findsNothing);
    expect(find.byKey(const ValueKey('liaison-highlight-42')), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
