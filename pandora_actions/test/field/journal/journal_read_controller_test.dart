import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/state/journal_read_controller.dart';

import 'support/journal_test_support.dart';

void main() {
  JournalReadController build(
    FakeJournalRepository repository, {
    String id = 'jrn-1',
    DateTime? instant,
  }) {
    return JournalReadController(
      repository: repository,
      journalId: id,
      clock: TestJournalClock(instant ?? journalTestInstant),
    );
  }

  group('只读全文', () {
    test('读取成功：得到原文，且只发生读取（无任何写入）', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', worked: '当天原文', plan: '后续计划'),
      );
      final JournalReadController controller = build(repository);

      await controller.load();

      expect(controller.phase, JournalReadPhase.ready);
      expect(controller.entry?.workedText, '当天原文');
      expect(controller.entry?.planText, '后续计划');
      expect(repository.readCount, 1);
      expect(repository.saveCount, 0);
    });

    test('当天日志同样只读；历史日志不属于当前业务日', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      repository.todayEntry = sampleEntry(id: 'today');
      final JournalReadController today = build(repository, id: 'today');
      await today.load();
      expect(today.isBusinessToday, isTrue);

      repository.todayEntry = sampleEntry(
        id: 'old',
        businessDate: DateTime(2026, 8, 20),
      );
      final JournalReadController history = build(repository, id: 'old');
      await history.load();
      expect(history.isBusinessToday, isFalse);
      expect(history.phase, JournalReadPhase.ready);
    });

    test('不存在的日志：notFound 而不是空白内容', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalReadController controller = build(repository, id: 'missing');

      await controller.load();

      expect(controller.phase, JournalReadPhase.notFound);
      expect(controller.entry, isNull);
      expect(controller.failureMessage, contains('missing'));
    });

    test('无查看权限：denied', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        readFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看该日志',
        ),
      );
      final JournalReadController controller = build(repository);

      await controller.load();

      expect(controller.phase, JournalReadPhase.denied);
      expect(controller.failureMessage, '当前账号无权查看该日志');
    });

    test('未连接默认实现：真实失败且用户文案可读', () async {
      final JournalReadController controller = JournalReadController(
        repository: const UnavailableJournalRepository(),
        journalId: 'jrn-1',
        clock: TestJournalClock(journalTestInstant),
      );

      await controller.load();

      expect(controller.phase, JournalReadPhase.failed);
      expect(controller.failureMessage, contains('暂时无法读取'));
      expect(controller.entry, isNull);
    });

    test('已读到内容时不重复读取', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(),
      );
      final JournalReadController controller = build(repository);
      await controller.load();
      await controller.load();
      expect(repository.readCount, 1);
    });
  });

  group('只读全文：刷新与取消', () {
    test('刷新失败保留已读内容并提示失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '已读原文'),
      );
      final JournalReadController controller = build(repository);
      await controller.load();

      repository.readFailure = const JournalFailure(
        JournalFailureKind.unexpected,
        '网络中断',
      );
      await controller.refresh();

      expect(controller.phase, JournalReadPhase.ready);
      expect(controller.entry?.workedText, '已读原文');
      expect(controller.failureMessage, contains('刷新失败'));
    });

    test('刷新可读到更新后的原文（只读，不写）', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', worked: '旧原文'),
      );
      final JournalReadController controller = build(repository);
      await controller.load();

      repository.todayEntry = sampleEntry(id: 'jrn-1', worked: '新原文');
      await controller.refresh();

      expect(controller.entry?.workedText, '新原文');
      expect(repository.saveCount, 0);
    });

    test('离开可见范围后作废在途读取，迟到响应不回写', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文'),
        readDelay: const Duration(milliseconds: 30),
      );
      final JournalReadController controller = build(repository);

      final Future<void> pending = controller.load();
      controller.cancelPending('hidden');

      expect(controller.phase, JournalReadPhase.failed);
      expect(controller.failureMessage, contains('页面已切走'));

      await pending;
      expect(controller.entry, isNull);
      expect(controller.failureMessage, contains('页面已切走'));
    });

    test('作废后可重新读取（不留常驻加载态）', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文'),
        readDelay: const Duration(milliseconds: 20),
      );
      final JournalReadController controller = build(repository);
      final Future<void> pending = controller.load();
      controller.cancelPending('hidden');
      await pending;

      repository.readDelay = Duration.zero;
      await controller.load();
      expect(controller.phase, JournalReadPhase.ready);
      expect(controller.entry?.workedText, '服务端原文');
    });
  });
}
