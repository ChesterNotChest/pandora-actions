import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/system/runtime_facts_source.dart';
import 'package:pandora_actions/admin/features/system/system_models.dart';

/// 运行环境读数的真实性与边界。
///
/// 运行在 VM 上时走 `runtime_facts_source_io.dart`；Web 分支由条件导入在
/// `flutter build web` 时选用，其可编译性由发布构建验证（见 coverage U3）。
void main() {
  group('运行环境读数', () {
    test('返回真实平台标识，族名与该标识一致', () {
      final RuntimeFacts facts = RuntimeFactsSource.forCurrentRuntime().load();

      expect(facts.platformDetail, isNotEmpty);
      expect(
        facts.platformFamily,
        RuntimePlatformFamily.parse(facts.platformDetail),
        reason: '平台族必须由运行环境标识解析得出',
      );
      expect(kIsWeb, isFalse, reason: '测试进程运行在非 Web 目标上');
      expect(facts.platformFamily, isNot(RuntimePlatformFamily.web));
    });

    test('构建模式与当前编译期模式一致，不使用可配置值', () {
      final RuntimeFacts facts = RuntimeFactsSource.forCurrentRuntime().load();

      expect(kDebugMode, isTrue, reason: 'flutter test 运行在 debug 模式');
      expect(facts.buildMode, RuntimeBuildMode.debug);
    });

    test('非 Web 不报告渲染器时置空，不编造渲染器名称', () {
      final RuntimeFacts facts = RuntimeFactsSource.forCurrentRuntime().load();

      expect(facts.rendererName, isNull);
    });

    test('同一环境重复读取得到一致事实', () {
      final RuntimeFactsSource source = RuntimeFactsSource.forCurrentRuntime();

      expect(source.load(), source.load());
      expect(source.load().hashCode, source.load().hashCode);
    });
  });

  group('平台族解析', () {
    test('已知标识映射到对应族并给出显示名', () {
      expect(
        RuntimePlatformFamily.parse('windows'),
        RuntimePlatformFamily.windows,
      );
      expect(RuntimePlatformFamily.parse('macos'), RuntimePlatformFamily.macos);
      expect(
        RuntimePlatformFamily.parse('darwin'),
        RuntimePlatformFamily.macos,
      );
      expect(RuntimePlatformFamily.parse('linux'), RuntimePlatformFamily.linux);
      expect(
        RuntimePlatformFamily.parse('android'),
        RuntimePlatformFamily.android,
      );
      expect(RuntimePlatformFamily.parse('ios'), RuntimePlatformFamily.ios);
      expect(RuntimePlatformFamily.parse('web'), RuntimePlatformFamily.web);
      expect(RuntimePlatformFamily.windows.label, 'Windows');
      expect(RuntimePlatformFamily.web.label, 'Web / 浏览器');
    });

    test('大小写与首尾空白不影响解析', () {
      expect(
        RuntimePlatformFamily.parse(' Windows '),
        RuntimePlatformFamily.windows,
      );
      expect(RuntimePlatformFamily.parse('LINUX'), RuntimePlatformFamily.linux);
    });

    test('未知标识落到 other，并保留原始字符串供核对', () {
      const String raw = 'plan9';
      final RuntimePlatformFamily family = RuntimePlatformFamily.parse(raw);

      expect(family, RuntimePlatformFamily.other);
      expect(family.label, '未知平台');
      expect(
        RuntimeFacts(
          platformFamily: family,
          platformDetail: raw,
          buildMode: RuntimeBuildMode.debug,
        ).platformDetail,
        raw,
      );
    });
  });

  group('构建模式显示', () {
    test('三个模式各有真实字面量与说明', () {
      expect(RuntimeBuildMode.debug.display, 'debug（调试构建）');
      expect(RuntimeBuildMode.profile.display, 'profile（性能分析构建）');
      expect(RuntimeBuildMode.release.display, 'release（发布构建）');
    });
  });
}
