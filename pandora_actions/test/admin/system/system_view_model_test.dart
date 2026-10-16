import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/system/system_models.dart';
import 'package:pandora_actions/admin/features/system/system_view_model.dart';

RuntimeFacts _facts({
  String platformIdentifier = 'windows',
  RuntimeBuildMode buildMode = RuntimeBuildMode.release,
  String? rendererName,
}) =>
    RuntimeFacts(
      platformFamily: RuntimePlatformFamily.parse(platformIdentifier),
      platformDetail: platformIdentifier,
      buildMode: buildMode,
      rendererName: rendererName,
    );

void main() {
  group('展示模型（Requirement 展示既有运行时信息）', () {
    test('逐行给出运行平台、构建模式与渲染器三项，顺序固定', () {
      final SystemInfoViewModel model = SystemInfoViewModel(
        facts: _facts(
          platformIdentifier: 'windows',
          buildMode: RuntimeBuildMode.release,
          rendererName: 'CanvasKit',
        ),
      );

      expect(
        model.rows.map((SystemFact fact) => fact.label).toList(),
        <String>[
          RuntimeFactLabels.platform,
          RuntimeFactLabels.buildMode,
          RuntimeFactLabels.renderer,
        ],
      );
      expect(
        model.rows.map((SystemFact fact) => fact.value).toList(),
        <String>[
          'Windows（windows）',
          'release（发布构建）',
          'CanvasKit',
        ],
      );
    });

    test('运行平台取值同时给出族名与原始标识', () {
      expect(
        SystemInfoViewModel(facts: _facts(platformIdentifier: 'macos'))
            .platformValue,
        'macOS（macos）',
      );
      expect(
        SystemInfoViewModel(facts: _facts(platformIdentifier: 'linux'))
            .platformValue,
        'Linux（linux）',
      );
    });

    test('未报告的渲染器如实说明，不写猜测值', () {
      final String value =
          SystemInfoViewModel(facts: _facts(rendererName: null)).rendererValue;

      expect(value, RuntimeFactLabels.notReported);
      expect(value, isNot(contains('CanvasKit')));
      expect(value, isNot(contains('skwasm')));
      expect(value, isNot(contains('Impeller')));
    });

    test('渲染器名称为空白时同样按未报告处理', () {
      expect(
        SystemInfoViewModel(facts: _facts(rendererName: '   ')).rendererValue,
        RuntimeFactLabels.notReported,
      );
    });

    test('无法识别的平台保留原始标识，不伪装成已知平台', () {
      final SystemFact platform =
          SystemInfoViewModel(facts: _facts(platformIdentifier: 'plan9'))
              .rows
              .first;

      expect(platform.value, contains('plan9'));
      expect(platform.value, contains(RuntimePlatformFamily.other.label));
    });

    test('三个构建模式都如实显示，不统一写成固定值', () {
      for (final RuntimeBuildMode mode in RuntimeBuildMode.values) {
        expect(
          SystemInfoViewModel(facts: _facts(buildMode: mode)).buildModeValue,
          mode.display,
        );
      }
    });

    test('SystemFact 相等性按标签与取值判定', () {
      const SystemFact a = SystemFact(label: '运行平台', value: 'Windows（windows）');
      const SystemFact b = SystemFact(label: '运行平台', value: 'Windows（windows）');
      const SystemFact c = SystemFact(label: '构建模式', value: 'release（发布构建）');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect(a.toString(), contains('运行平台'));
    });
  });
}
