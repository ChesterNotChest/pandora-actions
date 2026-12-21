import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'editorial_icon.dart';

/// 图标主题 —— 全应用同一系列的手绘轮廓语言。
///
/// 覆盖本项目**已有**功能，不因参考图新增入口；兔子或其他具象角色不作为品牌形象。
/// 图形全部由 Dart 路径绘制并随产物分发，不请求任何外部图标服务。
enum PaperGlyph {
  back,
  close,
  more,
  check,
  plus,
  minus,

  /// 圆形 X —— 名单编辑区的「移出」（不套用文字按钮的胶囊外形）。
  remove,

  /// 三横线把手 —— 名单编辑区的「拖动排序」。
  dragHandle,

  search,
  calendar,
  chevronLeft,
  chevronRight,
  chevronDown,
  person,
  bell,
  filter,
  sort,

  /// 循环箭头：用于**数据区失败重试**与下拉刷新的拉动提示。
  ///
  /// 注意它**不是**页眉刷新入口：页眉不得出现刷新动作，见 `PageHeader.exposesRefreshAction`。
  refreshHint,

  overflowVertical,
  overflowHorizontal,
  warning,
  info,
  journal,
  tasks,
  ai,
  home,
  list,
  edit,
  save,
  lock,
  logout,
  visibilityOff,
}

/// 手绘轮廓图标。
///
/// - 轮廓颜色取当前主题主文字色（可用 [color] 覆写为状态色）；
/// - 少量粉彩填色保持轻松的手账气质，珊瑚强调色仅作装饰；
/// - 同一层级内笔画粗细、视觉尺寸与细节密度一致（[AppIconSize]）。
class PaperIcon extends StatelessWidget {
  const PaperIcon(
    this.glyph, {
    super.key,
    this.size = AppIconSize.action,
    this.color,
    this.fill,
    this.semanticLabel,
  });

  final PaperGlyph glyph;
  final double size;
  final Color? color;

  /// 覆写装饰填色（默认取当前主题的粉彩角色）。
  final Color? fill;

  /// 图形含义不明确时给出准确名称；纯装饰留空。
  final String? semanticLabel;

  /// 需要粉彩填色的图形 —— 让「同一系列」有客观判据。
  static bool usesPastelFill(PaperGlyph glyph) => const <PaperGlyph>{
    PaperGlyph.home,
    PaperGlyph.tasks,
    PaperGlyph.ai,
    PaperGlyph.journal,
    PaperGlyph.calendar,
    PaperGlyph.person,
    PaperGlyph.bell,
    PaperGlyph.info,
    PaperGlyph.lock,
    PaperGlyph.logout,
  }.contains(glyph);

  /// 该图形在给定主题下的装饰填色。
  static Color pastelFor(PaperGlyph glyph, AppColors colors) {
    switch (glyph) {
      case PaperGlyph.home:
      case PaperGlyph.lock:
        return colors.butter;
      case PaperGlyph.calendar:
      case PaperGlyph.tasks:
        return colors.sky;
      case PaperGlyph.ai:
        return colors.lilac;
      case PaperGlyph.journal:
        return colors.mint;
      case PaperGlyph.person:
      case PaperGlyph.logout:
        return colors.coral;
      case PaperGlyph.bell:
        return colors.coralAccent;
      case PaperGlyph.info:
        return colors.sky;
      default:
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final Color stroke = color ?? colors.ink;
    if (colors.isAdminLight) {
      final symbol = switch (glyph) {
        PaperGlyph.back => EditorialGlyph.back,
        PaperGlyph.close => EditorialGlyph.close,
        PaperGlyph.more => EditorialGlyph.more,
        PaperGlyph.check => EditorialGlyph.check,
        PaperGlyph.plus => EditorialGlyph.plus,
        PaperGlyph.minus => EditorialGlyph.minus,
        PaperGlyph.remove => EditorialGlyph.close,
        PaperGlyph.dragHandle => EditorialGlyph.handle,
        PaperGlyph.search => EditorialGlyph.search,
        PaperGlyph.calendar => EditorialGlyph.calendar,
        PaperGlyph.chevronLeft => EditorialGlyph.left,
        PaperGlyph.chevronRight => EditorialGlyph.right,
        PaperGlyph.chevronDown => EditorialGlyph.down,
        PaperGlyph.person => EditorialGlyph.person,
        PaperGlyph.bell => EditorialGlyph.bell,
        PaperGlyph.filter => EditorialGlyph.filter,
        PaperGlyph.sort => EditorialGlyph.sort,
        PaperGlyph.refreshHint => EditorialGlyph.refresh,
        PaperGlyph.overflowVertical => EditorialGlyph.vertical,
        PaperGlyph.overflowHorizontal => EditorialGlyph.more,
        PaperGlyph.warning => EditorialGlyph.warning,
        PaperGlyph.info => EditorialGlyph.info,
        PaperGlyph.journal => EditorialGlyph.document,
        PaperGlyph.tasks => EditorialGlyph.check,
        PaperGlyph.ai => EditorialGlyph.spark,
        PaperGlyph.home => EditorialGlyph.home,
        PaperGlyph.list => EditorialGlyph.list,
        PaperGlyph.edit => EditorialGlyph.edit,
        PaperGlyph.save => EditorialGlyph.save,
        PaperGlyph.lock => EditorialGlyph.lock,
        PaperGlyph.logout => EditorialGlyph.logout,
        PaperGlyph.visibilityOff => EditorialGlyph.eyeOff,
      };
      return EditorialIcon(
        symbol,
        size: size,
        color: stroke,
        semanticLabel: semanticLabel,
      );
    }
    final Color resolvedFill =
        fill ??
        (usesPastelFill(glyph)
            ? pastelFor(glyph, colors)
            : colors.butter.withValues(alpha: 0.55));

    final Widget icon = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: PaperIconPainter(
          glyph: glyph,
          color: stroke,
          fillColor: resolvedFill,
          cheerful: CheerfulSkin.enabled(context),
        ),
        isComplex: false,
        willChange: false,
      ),
    );

    if (semanticLabel == null) {
      return ExcludeSemantics(child: icon);
    }
    return Semantics(label: semanticLabel, image: true, child: icon);
  }
}

/// 把 [PaperGlyph] 画到画布上。公开给日历画布一类需要自绘的场景复用。
class PaperIconPainter extends CustomPainter {
  const PaperIconPainter({
    required this.glyph,
    required this.color,
    required this.fillColor,
    this.cheerful = false,
  });

  final PaperGlyph glyph;
  final Color color;
  final Color fillColor;
  final bool cheerful;

  /// 设计栅格：24 × 24 逻辑单位。
  static const double grid = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = math.min(size.width, size.height);
    if (side <= 0) return;
    final double scale = side / grid;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(scale);

    final _Pen pen = _Pen(
      canvas: canvas,
      color: color,
      fillColor: fillColor,
      width: AppStroke.glyphStroke(grid),
      cheerful: cheerful,
    );
    _painters[glyph]!(pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.cheerful != cheerful;
}

typedef _GlyphPainter = void Function(_Pen pen);

/// 统一的绘制助手：手绘感的抖动只作用在**图形轮廓**上（正文、表格与点击区域保持规整）。
class _Pen {
  _Pen({
    required this.canvas,
    required this.color,
    required this.fillColor,
    required this.width,
    this.cheerful = false,
  }) : _stroke = Paint()
         ..style = PaintingStyle.stroke
         ..strokeCap = StrokeCap.round
         ..strokeJoin = StrokeJoin.round
         ..isAntiAlias = true
         ..color = color
         ..strokeWidth = width,
       _fill = Paint()
         ..style = PaintingStyle.fill
         ..isAntiAlias = true
         ..color = fillColor;

  final Canvas canvas;
  final Color color;
  final Color fillColor;
  final double width;
  final bool cheerful;
  final Paint _stroke;
  final Paint _fill;
  int _seed = 0;

  /// 手绘抖动：确定性的小幅偏移（同一图形每次绘制一致，不引入随机闪烁）。
  Offset _j(Offset p, double amount) {
    final int step = _seed++;
    final double dx = math.sin(step * 12.9898) * amount;
    final double dy = math.cos(step * 78.233) * amount;
    return Offset(p.dx + dx, p.dy + dy);
  }

  void poly(List<Offset> points, {bool closed = false, double jitter = 0.35}) {
    if (points.isEmpty) return;
    final Path path = Path();
    final Offset first = _j(points.first, jitter);
    path.moveTo(first.dx, first.dy);
    for (int i = 1; i < points.length; i++) {
      final Offset p = _j(points[i], jitter);
      path.lineTo(p.dx, p.dy);
    }
    if (closed) path.close();
    if (cheerful) {
      // A stable fine second stroke, never a changing transform or hit target.
      canvas.drawPath(
        path.shift(const Offset(.20, .12)),
        Paint()
          ..color = color.withValues(alpha: color.a * .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * .5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      _stroke.strokeWidth = width * .85;
    }
    canvas.drawPath(path, _stroke);
  }

  /// 手绘圆弧：由若干短折线拼成，避免完美几何圆带来的「科技图标」观感。
  void arc(
    Offset center,
    double radius, {
    double start = 0,
    double sweep = math.pi * 2,
    int segments = 0,
    double jitter = 0.3,
  }) {
    final int steps = segments > 0
        ? segments
        : math.max(6, (sweep.abs() * radius).ceil());
    final List<Offset> points = <Offset>[];
    for (int i = 0; i <= steps; i++) {
      final double t = start + sweep * (i / steps);
      points.add(
        Offset(
          center.dx + radius * math.cos(t),
          center.dy + radius * math.sin(t),
        ),
      );
    }
    poly(points, jitter: jitter);
  }

  void circle(
    Offset center,
    double radius, {
    bool filled = false,
    double jitter = 0.3,
  }) {
    if (filled) {
      canvas.drawCircle(center, radius, _fill);
    }
    arc(center, radius, jitter: jitter);
  }

  void fillCircle(Offset center, double radius) =>
      canvas.drawCircle(center, radius, _fill);

  void dot(Offset center, double radius) =>
      canvas.drawCircle(center, radius, _stroke);

  void line(Offset a, Offset b, {double jitter = 0.35}) =>
      poly(<Offset>[a, b], jitter: jitter);

  void fillPath(List<Offset> points) {
    final Path path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    path.close();
    canvas.drawPath(path, _fill);
  }
}

const Map<PaperGlyph, _GlyphPainter> _painters = <PaperGlyph, _GlyphPainter>{
  PaperGlyph.back: _gBack,
  PaperGlyph.close: _gClose,
  PaperGlyph.more: _gMore,
  PaperGlyph.check: _gCheck,
  PaperGlyph.plus: _gPlus,
  PaperGlyph.minus: _gMinus,
  PaperGlyph.remove: _gRemove,
  PaperGlyph.dragHandle: _gDragHandle,
  PaperGlyph.search: _gSearch,
  PaperGlyph.calendar: _gCalendar,
  PaperGlyph.chevronLeft: _gChevronLeft,
  PaperGlyph.chevronRight: _gChevronRight,
  PaperGlyph.chevronDown: _gChevronDown,
  PaperGlyph.person: _gPerson,
  PaperGlyph.bell: _gBell,
  PaperGlyph.filter: _gFilter,
  PaperGlyph.sort: _gSort,
  PaperGlyph.refreshHint: _gRefreshHint,
  PaperGlyph.overflowVertical: _gOverflowVertical,
  PaperGlyph.overflowHorizontal: _gOverflowHorizontal,
  PaperGlyph.warning: _gWarning,
  PaperGlyph.info: _gInfo,
  PaperGlyph.journal: _gJournal,
  PaperGlyph.tasks: _gTasks,
  PaperGlyph.ai: _gAi,
  PaperGlyph.home: _gHome,
  PaperGlyph.list: _gList,
  PaperGlyph.edit: _gEdit,
  PaperGlyph.save: _gSave,
  PaperGlyph.lock: _gLock,
  PaperGlyph.logout: _gLogout,
  PaperGlyph.visibilityOff: _gVisibilityOff,
};

void _gBack(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(14.5, 5.5),
    Offset(8, 12),
    Offset(14.5, 18.5),
  ]);
}

void _gClose(_Pen pen) {
  pen.line(const Offset(6.5, 6.5), const Offset(17.5, 17.5));
  pen.line(const Offset(17.5, 6.5), const Offset(6.5, 17.5));
}

void _gMore(_Pen pen) {
  pen.fillCircle(const Offset(6.5, 12), 1.6);
  pen.fillCircle(const Offset(12, 12), 1.6);
  pen.fillCircle(const Offset(17.5, 12), 1.6);
}

void _gCheck(_Pen pen) {
  pen.poly(const <Offset>[Offset(5.5, 12.5), Offset(10, 17), Offset(18.5, 7)]);
}

void _gPlus(_Pen pen) {
  pen.line(const Offset(12, 5.5), const Offset(12, 18.5));
  pen.line(const Offset(5.5, 12), const Offset(18.5, 12));
}

void _gMinus(_Pen pen) {
  pen.line(const Offset(5.5, 12), const Offset(18.5, 12));
}

void _gRemove(_Pen pen) {
  // 圆形 X：图标控件，不套用文字按钮的胶囊外形。
  pen.circle(const Offset(12, 12), 8.5);
  pen.line(const Offset(8.8, 8.8), const Offset(15.2, 15.2));
  pen.line(const Offset(15.2, 8.8), const Offset(8.8, 15.2));
}

void _gDragHandle(_Pen pen) {
  // 三横线拖动把手。
  pen.line(const Offset(5.5, 8.5), const Offset(18.5, 8.5), jitter: 0.2);
  pen.line(const Offset(5.5, 12), const Offset(18.5, 12), jitter: 0.2);
  pen.line(const Offset(5.5, 15.5), const Offset(18.5, 15.5), jitter: 0.2);
}

void _gSearch(_Pen pen) {
  pen.circle(const Offset(10.5, 10.5), 5.8);
  pen.line(const Offset(14.8, 14.8), const Offset(19.5, 19.5));
}

void _gCalendar(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(3.8, 6.2),
    Offset(20.2, 6.2),
    Offset(20.2, 20.2),
    Offset(3.8, 20.2),
  ]);
  pen.poly(const <Offset>[
    Offset(3.8, 6.2),
    Offset(20.2, 6.2),
    Offset(20.2, 20.2),
    Offset(3.8, 20.2),
  ], closed: true);
  pen.line(const Offset(3.8, 10.4), const Offset(20.2, 10.4), jitter: 0.2);
  pen.line(const Offset(8, 3.8), const Offset(8, 7.6));
  pen.line(const Offset(16, 3.8), const Offset(16, 7.6));
  pen.dot(const Offset(8, 14.6), 0.9);
  pen.dot(const Offset(12, 14.6), 0.9);
  pen.dot(const Offset(16, 14.6), 0.9);
}

void _gChevronLeft(_Pen pen) {
  pen.poly(const <Offset>[Offset(14.5, 6), Offset(8.5, 12), Offset(14.5, 18)]);
}

void _gChevronRight(_Pen pen) {
  pen.poly(const <Offset>[Offset(9.5, 6), Offset(15.5, 12), Offset(9.5, 18)]);
}

void _gChevronDown(_Pen pen) {
  pen.poly(const <Offset>[Offset(6, 9.5), Offset(12, 15.5), Offset(18, 9.5)]);
}

void _gPerson(_Pen pen) {
  pen.fillCircle(const Offset(12, 9.4), 4.1);
  pen.circle(const Offset(12, 9.4), 4.1);
  pen.poly(const <Offset>[
    Offset(4.6, 20.4),
    Offset(6.2, 15.9),
    Offset(17.8, 15.9),
    Offset(19.4, 20.4),
  ]);
}

void _gBell(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(6.4, 17.2),
    Offset(6.4, 11.4),
    Offset(12, 5.2),
    Offset(17.6, 11.4),
    Offset(17.6, 17.2),
  ]);
  pen.fillPath(const <Offset>[
    Offset(6.4, 17.2),
    Offset(6.4, 11.4),
    Offset(12, 5.2),
    Offset(17.6, 11.4),
    Offset(17.6, 17.2),
  ]);
  pen.line(const Offset(4.8, 17.4), const Offset(19.2, 17.4), jitter: 0.2);
  pen.arc(const Offset(12, 18.6), 2.2, start: 0, sweep: math.pi);
}

void _gFilter(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(4.5, 6),
    Offset(19.5, 6),
    Offset(13.6, 13),
    Offset(13.6, 19.4),
    Offset(10.4, 17.4),
    Offset(10.4, 13),
  ], closed: true);
}

void _gSort(_Pen pen) {
  pen.line(const Offset(7.5, 5.6), const Offset(7.5, 18.4));
  pen.poly(const <Offset>[
    Offset(4.6, 15.6),
    Offset(7.5, 18.6),
    Offset(10.4, 15.6),
  ]);
  pen.line(const Offset(16.5, 18.4), const Offset(16.5, 5.6));
  pen.poly(const <Offset>[
    Offset(13.6, 8.4),
    Offset(16.5, 5.4),
    Offset(19.4, 8.4),
  ]);
}

void _gRefreshHint(_Pen pen) {
  pen.arc(
    const Offset(12, 12),
    7.4,
    start: -math.pi * 0.35,
    sweep: math.pi * 1.72,
  );
  pen.poly(const <Offset>[
    Offset(15.4, 3.1),
    Offset(18.6, 6.0),
    Offset(15.0, 8.4),
  ]);
}

void _gOverflowVertical(_Pen pen) {
  pen.poly(const <Offset>[Offset(6.5, 9), Offset(12, 3.6), Offset(17.5, 9)]);
  pen.poly(const <Offset>[Offset(6.5, 15), Offset(12, 20.4), Offset(17.5, 15)]);
}

void _gOverflowHorizontal(_Pen pen) {
  pen.poly(const <Offset>[Offset(9, 6.5), Offset(3.6, 12), Offset(9, 17.5)]);
  pen.poly(const <Offset>[Offset(15, 6.5), Offset(20.4, 12), Offset(15, 17.5)]);
}

void _gWarning(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(12, 4.2),
    Offset(20.6, 19.4),
    Offset(3.4, 19.4),
  ], closed: true);
  pen.line(const Offset(12, 9.4), const Offset(12, 14.4));
  pen.dot(const Offset(12, 17), 0.95);
}

void _gInfo(_Pen pen) {
  pen.fillCircle(const Offset(12, 12), 8.2);
  pen.circle(const Offset(12, 12), 8.2);
  pen.line(const Offset(12, 11), const Offset(12, 16.6));
  pen.dot(const Offset(12, 7.9), 0.95);
}

void _gJournal(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(4.6, 4.6),
    Offset(18.4, 4.6),
    Offset(18.4, 19.6),
    Offset(4.6, 19.6),
  ]);
  pen.poly(const <Offset>[
    Offset(4.6, 4.6),
    Offset(18.4, 4.6),
    Offset(18.4, 19.6),
    Offset(4.6, 19.6),
  ], closed: true);
  pen.line(const Offset(8.4, 9.2), const Offset(15.4, 9.2), jitter: 0.2);
  pen.line(const Offset(8.4, 12.4), const Offset(15.4, 12.4), jitter: 0.2);
  pen.line(const Offset(8.4, 15.6), const Offset(12.6, 15.6), jitter: 0.2);
}

void _gTasks(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(3.8, 5.0),
    Offset(20.2, 5.0),
    Offset(20.2, 19.6),
    Offset(3.8, 19.6),
  ]);
  pen.poly(const <Offset>[
    Offset(3.8, 5.0),
    Offset(20.2, 5.0),
    Offset(20.2, 19.6),
    Offset(3.8, 19.6),
  ], closed: true);
  pen.poly(const <Offset>[
    Offset(6.6, 9.4),
    Offset(8.4, 11.1),
    Offset(11.2, 7.9),
  ]);
  pen.line(const Offset(13, 9.4), const Offset(17.4, 9.4), jitter: 0.2);
  pen.poly(const <Offset>[
    Offset(6.6, 15.6),
    Offset(8.4, 17.3),
    Offset(11.2, 14.1),
  ]);
  pen.line(const Offset(13, 15.6), const Offset(17.4, 15.6), jitter: 0.2);
}

void _gAi(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(4.4, 5.0),
    Offset(19.6, 5.0),
    Offset(19.6, 16.4),
    Offset(4.4, 16.4),
  ]);
  pen.poly(const <Offset>[
    Offset(4.4, 5.0),
    Offset(19.6, 5.0),
    Offset(19.6, 16.4),
    Offset(4.4, 16.4),
  ], closed: true);
  pen.poly(const <Offset>[
    Offset(8.4, 16.6),
    Offset(8.4, 20.2),
    Offset(12.6, 16.6),
  ]);
  pen.dot(const Offset(8.8, 10.7), 0.85);
  pen.dot(const Offset(12, 10.7), 0.85);
  pen.dot(const Offset(15.2, 10.7), 0.85);
}

void _gHome(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(3.8, 11.4),
    Offset(12, 4.2),
    Offset(20.2, 11.4),
    Offset(20.2, 19.8),
    Offset(3.8, 19.8),
  ]);
  pen.poly(const <Offset>[
    Offset(3.8, 11.4),
    Offset(12, 4.2),
    Offset(20.2, 11.4),
  ]);
  pen.poly(const <Offset>[
    Offset(6.0, 10.8),
    Offset(6.0, 19.8),
    Offset(18.0, 19.8),
    Offset(18.0, 10.8),
  ]);
  pen.poly(const <Offset>[
    Offset(10.0, 19.8),
    Offset(10.0, 14.6),
    Offset(14.0, 14.6),
    Offset(14.0, 19.8),
  ]);
}

void _gList(_Pen pen) {
  const List<double> rows = <double>[7.2, 12, 16.8];
  for (final double y in rows) {
    pen.dot(const Offset(6.2, 7.2), 0.9);
    pen.line(Offset(9.4, y), Offset(18.2, y), jitter: 0.2);
  }
}

void _gEdit(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(5.2, 18.8),
    Offset(6.4, 14.4),
    Offset(15.4, 5.4),
    Offset(18.6, 8.6),
    Offset(9.6, 17.6),
  ], closed: true);
  pen.line(const Offset(13.8, 7.0), const Offset(17.0, 10.2));
}

void _gSave(_Pen pen) {
  pen.poly(const <Offset>[
    Offset(4.8, 5.2),
    Offset(16.2, 5.2),
    Offset(19.2, 8.2),
    Offset(19.2, 18.8),
    Offset(4.8, 18.8),
  ], closed: true);
  pen.poly(const <Offset>[
    Offset(8.4, 5.2),
    Offset(8.4, 10.0),
    Offset(15.6, 10.0),
    Offset(15.6, 5.2),
  ]);
  pen.poly(const <Offset>[
    Offset(8.0, 13.6),
    Offset(16.0, 13.6),
    Offset(16.0, 18.8),
    Offset(8.0, 18.8),
  ]);
}

void _gLock(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(5.6, 11.0),
    Offset(18.4, 11.0),
    Offset(18.4, 19.8),
    Offset(5.6, 19.8),
  ]);
  pen.poly(const <Offset>[
    Offset(5.6, 11.0),
    Offset(18.4, 11.0),
    Offset(18.4, 19.8),
    Offset(5.6, 19.8),
  ], closed: true);
  pen.arc(const Offset(12, 10.4), 4.1, start: math.pi, sweep: math.pi);
  pen.line(const Offset(12, 14.4), const Offset(12, 16.6));
}

void _gLogout(_Pen pen) {
  pen.fillPath(const <Offset>[
    Offset(4.4, 5.4),
    Offset(11.6, 5.4),
    Offset(11.6, 18.6),
    Offset(4.4, 18.6),
  ]);
  pen.poly(const <Offset>[
    Offset(4.4, 5.4),
    Offset(11.6, 5.4),
    Offset(11.6, 18.6),
    Offset(4.4, 18.6),
  ], closed: true);
  pen.line(const Offset(10.2, 12), const Offset(19.4, 12));
  pen.poly(const <Offset>[
    Offset(16.6, 8.8),
    Offset(19.8, 12),
    Offset(16.6, 15.2),
  ]);
}

void _gVisibilityOff(_Pen pen) {
  pen.arc(
    const Offset(12, 12),
    7.6,
    start: math.pi * 1.15,
    sweep: math.pi * 0.7,
  );
  pen.arc(
    const Offset(12, 12),
    7.6,
    start: math.pi * 0.15,
    sweep: math.pi * 0.7,
  );
  pen.circle(const Offset(12, 12), 2.4);
  pen.line(const Offset(5.2, 19.2), const Offset(18.8, 4.8));
}
