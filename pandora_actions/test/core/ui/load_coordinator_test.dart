import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 加载协调的语义：合并、超时、作废、草稿保留、分页世代。
///
/// 这些是「刷新复用加载协调并保持分页结果一致」与「刷新保留上下文与未保存编辑」
/// 两条要求里最关键、也最难靠界面断言的部分。
void main() {
  late LoadCoordinator coordinator;

  setUp(() => coordinator = LoadCoordinator());
  tearDown(() => coordinator.dispose());

  test('条件轮询无变化保留对象且不通知', () async {
    final value = Object();
    await coordinator.read(LoadRequest(key: 'month', load: () async => value));
    var notifications = 0;
    coordinator.addListener(() => notifications++);
    final result = await coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        load: () async => const LoadNoChange(),
      ),
    );
    expect(result.notModified, isTrue);
    expect(identical(result.data, value), isTrue);
    expect(identical(coordinator.dataOf('month'), value), isTrue);
    expect(coordinator.phaseOf('month'), LoadPhase.ready);
    expect(coordinator.isInFlight('month'), isFalse);
    expect(notifications, 0);
  });

  test('后台网络失败保留已发布状态，后续304不留下错误', () async {
    final value = Object();
    await coordinator.read(LoadRequest(key: 'month', load: () async => value));
    var notifications = 0;
    coordinator.addListener(() => notifications++);
    final failed = await coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        silentFailure: (_) => true,
        load: () async => throw StateError('network'),
      ),
    );
    expect(failed.phase, LoadPhase.failed);
    expect(failed.error, isA<StateError>());
    expect(coordinator.phaseOf('month'), LoadPhase.ready);
    expect(coordinator.errorOf('month'), isNull);
    expect(identical(coordinator.dataOf('month'), value), isTrue);
    final unchanged = await coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        load: () async => const LoadNoChange(),
      ),
    );
    expect(unchanged.notModified, isTrue);
    expect(coordinator.phaseOf('month'), LoadPhase.ready);
    expect(notifications, 0);
  });

  test('非静默失败后的304通知恢复，但不替换原数据', () async {
    final value = Object();
    await coordinator.read(LoadRequest(key: 'month', load: () async => value));
    await coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        load: () async => throw StateError('server'),
      ),
    );
    expect(coordinator.phaseOf('month'), LoadPhase.failed);
    var notifications = 0;
    coordinator.addListener(() => notifications++);
    final result = await coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        load: () async => const LoadNoChange(),
      ),
    );
    expect(result.notModified, isTrue);
    expect(identical(result.data, value), isTrue);
    expect(coordinator.phaseOf('month'), LoadPhase.ready);
    expect(notifications, 1);
  });

  test('主动完整刷新不被在途条件轮询合并', () async {
    final gate = Completer<Object?>();
    await coordinator.read(LoadRequest(key: 'month', load: () async => 'old'));
    final poll = coordinator.read(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.conditionalPoll,
        load: () => gate.future,
      ),
    );
    final full = await coordinator.refresh(
      LoadRequest(
        key: 'month',
        intent: LoadReadIntent.fullRefresh,
        load: () async => 'new',
      ),
    );
    gate.complete(const LoadNoChange());
    expect(full.data, 'new');
    expect((await poll).phase, LoadPhase.stale);
    expect(coordinator.dataOf('month'), 'new');
  });

  test('读取重建后旧读取仍被视为取消', () async {
    final Completer<void> oldGate = Completer<void>();
    late bool Function() oldCancelled;
    final Future<LoadResult<Object?>> old = coordinator.read(
      LoadRequest(
        key: 'month',
        load: () async {
          oldCancelled = coordinator.cancellationCheck('month');
          await oldGate.future;
          return null;
        },
      ),
    );
    coordinator.reset('month');
    await coordinator.read(LoadRequest(key: 'month', load: () async => 'new'));
    expect(oldCancelled(), isTrue);
    oldGate.complete();
    expect((await old).phase, LoadPhase.stale);
  });

  group('同一数据源不重复并发', () {
    test('同 key 的并发读取合并为一次真实请求', () async {
      int loads = 0;
      final Completer<String> gate = Completer<String>();
      LoadRequest request() => LoadRequest(
        key: 'home:tasks',
        load: () {
          loads += 1;
          return gate.future;
        },
      );

      final Future<LoadResult<Object?>> a = coordinator.read(request());
      final Future<LoadResult<Object?>> b = coordinator.read(request());
      final Future<LoadResult<Object?>> c = coordinator.refresh(request());

      expect(loads, 1);
      expect(coordinator.isInFlight('home:tasks'), isTrue);
      gate.complete('十大任务');
      expect((await a).data, '十大任务');
      expect((await b).data, '十大任务');
      expect((await c).data, '十大任务');
      expect(loads, 1);
      // 完成后不再标记在途。
      expect(coordinator.isInFlight('home:tasks'), isFalse);
    });

    test('不同 key 的多数据源可分别读取', () async {
      int loads = 0;
      Future<LoadResult<Object?>> read(String key) => coordinator.read(
        LoadRequest(
          key: key,
          load: () async {
            loads += 1;
            return key;
          },
        ),
      );

      await Future.wait<LoadResult<Object?>>(<Future<LoadResult<Object?>>>[
        read('home:top'),
        read('home:logs'),
        read('home:mine'),
      ]);
      expect(loads, 3);
      expect(coordinator.dataOf('home:top'), 'home:top');
      expect(coordinator.dataOf('home:logs'), 'home:logs');
    });

    test('完成后再读取开启新一轮（不是永久合并）', () async {
      int loads = 0;
      Future<LoadResult<Object?>> read() => coordinator.read(
        LoadRequest(
          key: 'k',
          load: () async {
            loads += 1;
            return loads;
          },
        ),
      );

      await read();
      await read();
      expect(loads, 2);
      expect(coordinator.dataOf('k'), 2);
    });
  });

  group('阶段与世代', () {
    test('首取 loading → ready；有数据后刷新为 refreshing', () async {
      int phaseDuringRefresh = -1;
      await coordinator.read(LoadRequest(key: 'k', load: () async => 'v1'));
      expect(coordinator.phaseOf('k'), LoadPhase.ready);
      expect(coordinator.dataOf('k'), 'v1');

      await coordinator.refresh(
        LoadRequest(
          key: 'k',
          load: () async {
            phaseDuringRefresh = coordinator.phaseOf('k').index;
            return 'v2';
          },
        ),
      );
      expect(phaseDuringRefresh, LoadPhase.refreshing.index);
      expect(coordinator.dataOf('k'), 'v2');
    });

    test('在途读取被复用作废流程，旧响应不覆盖新上下文', () async {
      int loads = 0;
      final Completer<String> gate = Completer<String>();
      LoadRequest request() => LoadRequest(
        key: 'k',
        load: () {
          loads += 1;
          return gate.future;
        },
      );

      final Future<LoadResult<Object?>> first = coordinator.read(request());
      expect(coordinator.epochOf('k'), 1);
      expect(loads, 1);

      // 在途期间再来一次（切回/下拉）：复用同一轮，不叠加请求、也不递增世代。
      final Future<LoadResult<Object?>> second = coordinator.refresh(request());
      expect(coordinator.epochOf('k'), 1, reason: '在途请求被复用，不开新一轮');
      expect(loads, 1, reason: '同一数据源不重复并发');

      gate.complete('数据');
      expect((await first).data, '数据');
      expect((await second).data, '数据');
    });

    test('完成后的新一轮递增世代号，旧世代响应被丢弃', () async {
      final Completer<String> first = Completer<String>();
      final Future<LoadResult<Object?>> pending = coordinator.read(
        LoadRequest(key: 'k', load: () => first.future),
      );
      expect(coordinator.epochOf('k'), 1);

      // 第一轮完成后再刷新：这才开启新一轮。
      first.complete('第一轮');
      await pending;
      expect(coordinator.epochOf('k'), 1);

      final Completer<String> second = Completer<String>();
      final Future<LoadResult<Object?>> refresh = coordinator.refresh(
        LoadRequest(key: 'k', load: () => second.future),
      );
      expect(coordinator.epochOf('k'), 2, reason: '新的一轮必须递增世代号');
      second.complete('新上下文');
      expect((await refresh).data, '新上下文');
      expect(coordinator.dataOf('k'), '新上下文');
    });

    test('作废旧世代后迟到响应不写回', () async {
      final Completer<String> first = Completer<String>();
      final Future<LoadResult<Object?>> pending = coordinator.read(
        LoadRequest(key: 'k', load: () => first.future),
      );

      // cancel 递增世代并作废本轮。
      coordinator.cancel('k');
      expect(coordinator.epochOf('k'), 2);

      first.complete('旧上下文');
      final LoadResult<Object?> stale = await pending;
      expect(stale.phase, LoadPhase.stale);
      expect(stale.error, isA<LoadCancelled>());
      expect(coordinator.dataOf('k'), isNull, reason: '旧响应不得写回');
    });
  });

  group('超时按失败处理', () {
    test('达到超时即失败，随后响应不改写页面', () async {
      final Completer<String> late = Completer<String>();
      late bool Function() cancelled;
      var timeoutCount = 0;
      final LoadResult<Object?> result = await coordinator.read(
        LoadRequest(
          key: 'k',
          timeout: const Duration(milliseconds: 20),
          onTimeout: () => timeoutCount++,
          load: () {
            cancelled = coordinator.cancellationCheck('k');
            return late.future;
          },
        ),
      );

      expect(result.phase, LoadPhase.failed);
      expect(result.error, isA<LoadTimeout>());
      expect(
        (result.error! as LoadTimeout).timeout,
        const Duration(milliseconds: 20),
      );
      expect(coordinator.isInFlight('k'), isFalse);
      expect(cancelled(), isTrue);
      expect(timeoutCount, 1);

      late.complete('迟到的正文');
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.dataOf('k'), isNull);
      expect(coordinator.phaseOf('k'), LoadPhase.failed);
    });

    test('刷新失败时保留已有有效内容，不把旧数据标为已更新', () async {
      await coordinator.read(LoadRequest(key: 'k', load: () async => '已展示的数据'));
      final LoadResult<Object?> result = await coordinator.refresh(
        LoadRequest(key: 'k', load: () async => throw StateError('读取失败')),
      );

      expect(result.phase, LoadPhase.failed);
      expect(result.data, '已展示的数据');
      expect(coordinator.dataOf('k'), '已展示的数据');
      expect(coordinator.errorOf('k'), isA<StateError>());
    });
  });

  group('取消与作废', () {
    test('cancel 结束进行中并让迟到响应落空', () async {
      final Completer<String> gate = Completer<String>();
      final Future<LoadResult<Object?>> pending = coordinator.read(
        LoadRequest(key: 'k', load: () => gate.future),
      );
      expect(coordinator.phaseOf('k'), LoadPhase.loading);

      coordinator.cancel('k');
      expect(coordinator.phaseOf('k'), LoadPhase.idle);
      expect(coordinator.isInFlight('k'), isFalse);

      gate.complete('迟到');
      expect((await pending).phase, LoadPhase.stale);
      expect(coordinator.dataOf('k'), isNull);
    });

    test('cancel 保留已有内容，不留下常驻加载态', () async {
      await coordinator.read(LoadRequest(key: 'k', load: () async => '内容'));
      final Completer<String> gate = Completer<String>();
      unawaited(
        coordinator.refresh(LoadRequest(key: 'k', load: () => gate.future)),
      );
      expect(coordinator.phaseOf('k'), LoadPhase.refreshing);

      coordinator.cancel('k');
      expect(coordinator.phaseOf('k'), LoadPhase.ready);
      expect(coordinator.dataOf('k'), '内容');
      gate.complete('迟到');
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.dataOf('k'), '内容');
    });

    test('cancelAll 让离开页面的一批读取全部作废', () async {
      for (final String key in <String>['a', 'b', 'c']) {
        unawaited(
          coordinator.read(
            LoadRequest(key: key, load: () => Completer<String>().future),
          ),
        );
        expect(coordinator.isInFlight(key), isTrue);
      }
      coordinator.cancelAll();
      for (final String key in <String>['a', 'b', 'c']) {
        expect(coordinator.isInFlight(key), isFalse);
        expect(coordinator.phaseOf(key), LoadPhase.idle);
      }
    });

    test('reset 清空状态与草稿', () async {
      await coordinator.read(
        LoadRequest(key: 'k', localDraft: '草稿', load: () async => '服务端'),
      );
      expect(coordinator.hasDraft('k'), isTrue);
      coordinator.reset('k');
      expect(coordinator.hasDraft('k'), isFalse);
      expect(coordinator.dataOf('k'), isNull);
      expect(coordinator.phaseOf('k'), LoadPhase.idle);
    });
  });

  group('本地草稿不被读取结果覆盖，也不被隐式提交', () {
    test('草稿在读取前后保持原样', () async {
      coordinator.setDraft('journal:today', '我还没保存的输入');
      final LoadResult<Object?> result = await coordinator.refresh(
        LoadRequest(key: 'journal:today', load: () async => '服务端原文'),
      );
      expect(result.data, '服务端原文');
      expect(coordinator.draftOf('journal:today'), '我还没保存的输入');
    });

    test('请求里携带的草稿会被登记，且与数据分开保存', () async {
      await coordinator.read(
        LoadRequest(
          key: 'k',
          localDraft: <String>['未保存的选择'],
          load: () async => '读取结果',
        ),
      );
      expect(coordinator.dataOf('k'), '读取结果');
      expect(coordinator.draftOf('k'), <String>['未保存的选择']);
    });

    test('takeDraft 取出后清除，供保存流程使用', () async {
      coordinator.setDraft('k', '草稿');
      expect(coordinator.takeDraft('k'), '草稿');
      expect(coordinator.hasDraft('k'), isFalse);
    });

    test('setDraft(null) 等价于清除', () {
      coordinator.setDraft('k', '草稿');
      coordinator.setDraft('k', null);
      expect(coordinator.hasDraft('k'), isFalse);
    });
  });

  group('按 key 精确重建', () {
    test('listenable 把该 key 的读写变化转发给订阅者', () async {
      int notifications = 0;
      final Listenable listenable = coordinator.listenable('k');
      listenable.addListener(() => notifications += 1);

      await coordinator.read(LoadRequest(key: 'k', load: () async => 'v'));
      expect(notifications, greaterThan(0));
    });
  });
}
