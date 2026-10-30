/// 视觉夹具遵守真实视图集合：仅展示进行中、待关闭或已关闭的有效关联任务。
library;

import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';

DateTime _d(int month, int day) => DateTime.utc(2026, month, day);
DateTime _at(int month, int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, month, day, hour, minute);

/// 周时间网格视觉基线：早班初始定位、09:15 正常片段、同日重叠、
/// 跨日午夜切段、日终零时长与长名称块内换行。
List<CalendarTask> weekTimeV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'wt-early',
      '早班巡检',
      _at(10, 12, 5, 30),
      end: _at(10, 12, 6, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 1),
    ),
    calendarTask(
      'wt-normal',
      '上午需求评审与方案确认',
      _at(10, 15, 9, 15),
      end: _at(10, 15, 10, 45),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 2),
    ),
    calendarTask(
      'wt-overlap-a',
      '客户方案确认',
      _at(10, 14, 9, 45),
      end: _at(10, 14, 11, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 3),
    ),
    calendarTask(
      'wt-overlap-b',
      '回归测试',
      _at(10, 14, 10),
      end: _at(10, 14, 10, 45),
      status: TaskStatus.closed,
      createdAt: _d(10, 4),
    ),
    calendarTask(
      'wt-long',
      '季度复盘：跨部门协作与交付节奏的完整回顾以及下一阶段改进计划',
      _at(10, 15, 6, 30),
      end: _at(10, 15, 8, 30),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 5),
    ),
    calendarTask(
      'wt-late',
      '日终零时长标记',
      _at(10, 14, 23, 59),
      status: TaskStatus.closed,
      createdAt: _d(10, 7),
    ),
  ];
}

/// 周时间网格的跨日场景：在基础夹具上增加一条周二 22:00 → 周三 02:30 的任务。
///
/// 单独成组，避免周一 00:00 的跨日片段把基础截图的初始滚动拉到 00:00。
List<CalendarTask> weekCrossDayV3Tasks() => <CalendarTask>[
  ...weekTimeV3Tasks(),
  calendarTask(
    'wt-cross',
    '夜间发布值守',
    _at(10, 13, 22),
    end: _at(10, 14, 2, 30),
    status: TaskStatus.closed,
    createdAt: _d(10, 6),
  ),
];

/// 月视图基线：连续跨天条、跨周分段、每格最多 3 行 + `+n` 计数。
///
/// 2026.10 的 5 周网格：28-4 / 5-11 / 12-18 / 19-25 / 26-1。
List<CalendarTask> monthV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'contract',
      '合同归档',
      _d(10, 1),
      end: _d(10, 2),
      status: TaskStatus.closed,
      createdAt: _d(9, 20),
    ),
    calendarTask(
      'duty',
      '国庆值班',
      _d(10, 3),
      end: _d(10, 4),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 21),
    ),
    calendarTask(
      'requirements',
      '需求收集',
      _d(10, 5),
      end: _d(10, 7),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 22),
    ),
    // 跨周任务：week1 尾段有右续接，week2 头段有左续接。
    calendarTask(
      'acceptance',
      '版本验收',
      _d(10, 9),
      end: _d(10, 14),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 23),
    ),
    calendarTask(
      'dashboard',
      '数据看板联调',
      _d(10, 12),
      end: _d(10, 16),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 24),
    ),
    calendarTask(
      'review',
      '需求评审',
      _d(10, 13),
      end: _d(10, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 25),
    ),
    calendarTask(
      'customer',
      '客户现场支持排期确认',
      _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(9, 26),
    ),
    calendarTask(
      'release',
      '发布准备',
      _d(10, 16),
      end: _d(10, 18),
      status: TaskStatus.closed,
      createdAt: _d(9, 27),
    ),
    calendarTask(
      'archive',
      '周报归档',
      _d(10, 18),
      status: TaskStatus.closed,
      createdAt: _d(9, 28),
    ),
    calendarTask(
      'next',
      '下一轮需求梳理',
      _d(10, 19),
      end: _d(10, 23),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 29),
    ),
    calendarTask(
      'client',
      '客户沟通',
      _d(10, 21),
      end: _d(10, 22),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 30),
    ),
    calendarTask(
      'retro',
      '月度交付复盘',
      _d(10, 26),
      end: _d(11, 1),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 1),
    ),
    calendarTask(
      'finance',
      '财务对账',
      _d(10, 28),
      end: _d(10, 30),
      status: TaskStatus.ongoing,
      createdAt: _d(10, 2),
    ),
    // 只在 10.14 / 10.15 各增加一条已关闭任务，使这两天覆盖数 >3，
    // 但前三条开放任务仍是可见集合，产生省略号而不打断连续条。
    calendarTask(
      'hidden14',
      '需求确认（未显示）',
      _d(10, 14),
      status: TaskStatus.closed,
      createdAt: _d(10, 3),
    ),
    calendarTask(
      'hidden15',
      '方案评审（未显示）',
      _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(10, 4),
    ),
  ];
}

/// 周视图基线：跨天条、非重叠合行、单日条与跨周续接。
List<CalendarTask> weekV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'acceptance',
      '版本验收',
      _d(10, 9),
      end: _d(10, 14),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 23),
    ),
    calendarTask(
      'release',
      '发布准备',
      _d(10, 16),
      end: _d(10, 18),
      status: TaskStatus.closed,
      createdAt: _d(9, 27),
    ),
    calendarTask(
      'dashboard',
      '数据看板联调',
      _d(10, 12),
      end: _d(10, 16),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 24),
    ),
    calendarTask(
      'review',
      '需求评审',
      _d(10, 13),
      end: _d(10, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 25),
    ),
    calendarTask(
      'archive',
      '周报归档',
      _d(10, 18),
      status: TaskStatus.closed,
      createdAt: _d(9, 28),
    ),
    calendarTask(
      'regression',
      '回归测试',
      _d(10, 14),
      status: TaskStatus.closed,
      createdAt: _d(9, 29),
    ),
    calendarTask(
      'customer',
      '客户现场支持排期确认',
      _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(9, 30),
    ),
    calendarTask(
      'training',
      '培训资料整理',
      _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(10, 1),
    ),
  ];
}

/// 重叠关系基线：完全包含 + 相同跨度。用于证明这些任务会被拆到不同行。
List<CalendarTask> weekOverlapV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'customer-wide',
      '客户季度回访',
      _d(10, 12),
      end: _d(10, 17),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 20),
    ),
    calendarTask(
      'regression-small',
      '回归测试',
      _d(10, 14),
      end: _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(9, 21),
    ),
    calendarTask(
      'equal-earlier',
      '需求确认',
      _d(10, 13),
      end: _d(10, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 22),
    ),
    calendarTask(
      'equal-later',
      '方案评审',
      _d(10, 14),
      end: _d(10, 16),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 23),
    ),
  ];
}

/// 周溢出：30 条整周任务全部互相重叠，first-fit 后需 30 行，必须可上下拖动。
List<CalendarTask> weekOverflowV3Tasks() => <CalendarTask>[
  for (int index = 1; index <= 30; index++)
    calendarTask(
      'w-over-${index.toString().padLeft(2, '0')}',
      '第 $index 条排期',
      _d(10, 12),
      end: _d(10, 18),
      status: index.isEven ? TaskStatus.ongoing : TaskStatus.closed,
      createdAt: _d(10, index.clamp(1, 30)),
    ),
];

/// 6 周月（2026.08）的大字号/小屏布局夹具。
List<CalendarTask> monthSixWeekV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'aug-cross-1',
      '跨月启动会',
      _d(7, 30),
      end: _d(8, 4),
      status: TaskStatus.ongoing,
      createdAt: _d(7, 20),
    ),
    calendarTask(
      'aug-a',
      '八月需求梳理',
      _d(8, 3),
      end: _d(8, 7),
      status: TaskStatus.ongoing,
      createdAt: _d(7, 21),
    ),
    calendarTask(
      'aug-b',
      '客户现场支持排期确认',
      _d(8, 5),
      end: _d(8, 6),
      status: TaskStatus.closed,
      createdAt: _d(7, 22),
    ),
    calendarTask(
      'aug-c',
      '回归测试',
      _d(8, 10),
      end: _d(8, 14),
      status: TaskStatus.ongoing,
      createdAt: _d(7, 23),
    ),
    calendarTask(
      'aug-d',
      '月末复盘与下一轮排期',
      _d(8, 24),
      end: _d(9, 6),
      status: TaskStatus.closed,
      createdAt: _d(8, 1),
    ),
    for (int index = 1; index <= 4; index++)
      calendarTask(
        'aug-extra-$index',
        '八月补充任务$index',
        _d(8, 12),
        status: TaskStatus.closed,
        createdAt: _d(8, index),
      ),
  ];
}

/// 日视图基线：D01 层级（名称/真实状态/起止/发起接收）。
List<CalendarTask> dayV3Tasks() {
  return <CalendarTask>[
    calendarTask(
      'd-review',
      '需求评审',
      _d(10, 13),
      end: _d(10, 15),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 20),
      creatorId: '11',
      creatorName: '李维',
      assigneeNames: const <String>['ChesterNotChest'],
      tagColorHex: '#AABBCC',
    ),
    calendarTask(
      'd-dashboard',
      '数据看板联调',
      _d(10, 12),
      end: _d(10, 16),
      status: TaskStatus.ongoing,
      createdAt: _d(9, 21),
      creatorId: '12',
      creatorName: '苏文岚',
      assigneeNames: const <String>['ChesterNotChest'],
      tagColorHex: '#D98B83',
    ),
    calendarTask(
      'd-customer',
      '客户现场支持排期确认',
      _d(10, 15),
      status: TaskStatus.toBeClosed,
      createdAt: _d(9, 22),
      creatorId: '13',
      creatorName: '陈维',
      assigneeNames: const <String>['ChesterNotChest'],
      tagColorHex: '#A9B96C',
    ),
    calendarTask(
      'd-training',
      '培训资料整理',
      _d(10, 15),
      status: TaskStatus.closed,
      createdAt: _d(9, 23),
      creatorId: '14',
      creatorName: '陈佳',
      assigneeNames: const <String>['ChesterNotChest'],
      tagColorHex: '#AF8DBC',
    ),
  ];
}
