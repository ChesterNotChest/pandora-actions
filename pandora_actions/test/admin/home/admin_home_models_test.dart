import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';

void main() {
  group('指标集合', () {
    test('恰好是规格规定的五项，且不含任务统计或效率指标', () {
      expect(
        HomeMetricId.values.map((HomeMetricId id) => id.label).toList(),
        <String>['在岗人数', '部门数', '团队数', '目标数', '绿墙'],
      );
      expect(HomeMetricId.countMetrics, hasLength(4));
      expect(
        HomeMetricId.countMetrics,
        isNot(contains(HomeMetricId.journalWall)),
      );

      final String allText = HomeMetricId.values
          .map((HomeMetricId id) => '${id.label}${id.sourceNote}')
          .join();
      for (final String forbidden in <String>['任务', '效率', '完成率', '占比']) {
        expect(
          allText.contains(forbidden),
          isFalse,
          reason: '指标文字不得出现「$forbidden」',
        );
      }
    });

    test('每项都有面向管理用户的业务口径说明', () {
      for (final HomeMetricId id in HomeMetricId.values) {
        expect(id.sourceNote.trim(), isNotEmpty);
      }
      // 业务口径：谁计、谁不计（不是实现字段名）。
      expect(HomeMetricId.activeHeadcount.sourceNote, contains('在岗'));
      expect(HomeMetricId.activeHeadcount.sourceNote, contains('离职'));
      expect(HomeMetricId.departmentCount.sourceNote, contains('已删除'));
      expect(HomeMetricId.teamCount.sourceNote, contains('已删除'));
      expect(HomeMetricId.goalCount.sourceNote, contains('已归档'));
      expect(HomeMetricId.goalCount.sourceNote, contains('仍计入'));
      expect(HomeMetricId.journalWall.sourceNote, contains('每天'));
      expect(HomeMetricId.journalWall.sourceNote, contains('日志'));
    });

    test('用户可见口径不出现实现术语', () {
      final String allText = HomeMetricId.values
          .map((HomeMetricId id) => '${id.label}${id.sourceNote}')
          .join();
      for (final String jargon in <String>[
        'DISABLED',
        '逻辑删除',
        '聚合',
        '记录数',
        '东八区',
        'OpenAPI',
      ]) {
        expect(
          allText.contains(jargon),
          isFalse,
          reason: '产品文案不得出现实现术语「$jargon」',
        );
      }
    });
  });

  group('MetricState', () {
    test('ready 才有数值，真实零也是 ready', () {
      const MetricState<int> zero = MetricState<int>.ready(0);
      expect(zero.isReady, isTrue);
      expect(zero.hasValue, isTrue);
      expect(zero.requireValue, 0);

      const MetricState<int> fortyTwo = MetricState<int>.ready(42);
      expect(fortyTwo.requireValue, 42);
    });

    test('失败与无权限都没有数值，绝不当 0', () {
      const MetricState<int> failed = MetricState<int>.failed(
        MetricFailure(kind: MetricFailureKind.unavailable, message: '未连接'),
      );
      const MetricState<int> denied = MetricState<int>.denied(
        MetricFailure(kind: MetricFailureKind.denied, message: '无权限'),
      );
      for (final MetricState<int> state in <MetricState<int>>[failed, denied]) {
        expect(state.hasValue, isFalse);
        expect(state.value, isNull);
        expect(() => state.requireValue, throwsStateError);
      }
      expect(failed.isFailed, isTrue);
      expect(denied.isDenied, isTrue);
    });

    test('loading 状态没有可展示数值', () {
      const MetricState<int> loading = MetricState<int>.loading();
      expect(loading.isLoading, isTrue);
      expect(loading.value, isNull);
      expect(() => loading.requireValue, throwsStateError);
    });
  });

  group('MetricFailure 文字', () {
    test('每条失败都有可读说明且不给出数值结论', () {
      final List<MetricFailure> failures = <MetricFailure>[
        MetricFailure.unavailable('未连接'),
        MetricFailure.denied('无权限'),
        MetricFailure.timeout(const Duration(seconds: 10), label: '团队数'),
        MetricFailure.invalidRead('读数重复'),
        MetricFailure.cancelled('绿墙'),
        MetricFailure.unexpected(StateError('x'), label: '目标数'),
      ];
      for (final MetricFailure failure in failures) {
        expect(failure.message.trim(), isNotEmpty);
        expect(
          failure.message.contains('0 条'),
          isFalse,
          reason: '失败文字不得给出 0 条之类的计数结论',
        );
        expect(failure.message.contains('0 人'), isFalse);
      }
      expect(failures[2].message, contains('10 秒'));
      expect(failures[3].message, contains('暂不可用'));
      expect(failures[4].kind, MetricFailureKind.cancelled);
      expect(failures[4].message, contains('已取消'));
      expect(failures[5].cause, isA<StateError>());
    });
  });

  group('未连接默认适配器', () {
    test('五个来源全部显式失败，不返回 0 或空集合', () async {
      const UnconnectedAdminHomeRepository repository =
          UnconnectedAdminHomeRepository();

      await expectLater(
        repository.readActiveHeadcount(),
        throwsA(isA<BackendUnavailable>()),
      );
      await expectLater(
        repository.readDepartmentCount(),
        throwsA(isA<BackendUnavailable>()),
      );
      await expectLater(
        repository.readTeamCount(),
        throwsA(isA<BackendUnavailable>()),
      );
      await expectLater(
        repository.readGoalCount(),
        throwsA(isA<BackendUnavailable>()),
      );
      await expectLater(
        repository.readJournalDailyCounts(
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 1),
        ),
        throwsA(isA<BackendUnavailable>()),
      );
    });

    test('失败文字说明后端契约缺失，不伪装成功', () {
      const BackendUnavailable failure = BackendUnavailable();
      // 给用户的是业务语言：说明接口尚未接入、承诺不显示模拟数据；
      // 技术原因（OpenAPI 为空 / Q-96）留在端口注释与 coverage，不进产品文案。
      expect(failure.message, contains('接口尚未接入'));
      expect(failure.message, contains('不会显示模拟数据'));
      expect(failure.message, isNot(contains('OpenAPI')));
      expect(failure.toString(), contains('BackendUnavailable'));
    });
  });

  group('JournalDayCount / JournalWallRead', () {
    test('每日读数只有业务日期与条数，相等性按两者判定', () {
      final JournalDayCount a = JournalDayCount(
        businessDate: DateTime.utc(2026, 9, 1),
        count: 3,
      );
      final JournalDayCount b = JournalDayCount(
        businessDate: DateTime.utc(2026, 9, 1),
        count: 3,
      );
      final JournalDayCount c = JournalDayCount(
        businessDate: DateTime.utc(2026, 9, 2),
        count: 3,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), contains('count: 3'));
    });

    test('聚合读数带服务端声明覆盖范围，未列出的日期按 0 条计', () {
      final JournalWallRead read = JournalWallRead(
        from: DateTime.utc(2026, 8, 1),
        to: DateTime.utc(2026, 8, 3),
        days: <JournalDayCount>[
          JournalDayCount(businessDate: DateTime.utc(2026, 8, 2), count: 1),
        ],
      );
      expect(read.from, DateTime.utc(2026, 8, 1));
      expect(read.to, DateTime.utc(2026, 8, 3));
      expect(read.days, hasLength(1));
      expect(read.toString(), contains('days: 1'));
    });
  });
}
