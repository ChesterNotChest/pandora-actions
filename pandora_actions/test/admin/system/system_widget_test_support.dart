import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/features/system/runtime_facts_source.dart';
import 'package:pandora_actions/admin/features/system/system_models.dart';
import 'package:pandora_actions/admin/pages/admin_system_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 运行环境事实的测试替身 —— 只提供可核对的固定读数，**不**进入生产路径。
class FakeRuntimeFactsSource implements RuntimeFactsSource {
  FakeRuntimeFactsSource({
    this.platformIdentifier = 'windows',
    this.buildMode = RuntimeBuildMode.debug,
    this.rendererName,
    this.loadCount,
  });

  final String platformIdentifier;
  final RuntimeBuildMode buildMode;
  final String? rendererName;

  /// 每次 [load] 自增，用于核对页面只读一次运行环境。
  final List<int>? loadCount;

  @override
  RuntimeFacts load() {
    loadCount?.add(1);
    return RuntimeFacts(
      platformFamily: RuntimePlatformFamily.parse(platformIdentifier),
      platformDetail: platformIdentifier,
      buildMode: buildMode,
      rendererName: rendererName,
    );
  }
}

/// 系统信息页测试外壳：真实主题 + 可选注入事实来源。
///
/// 页面本身不定义路由表（归 `frontend--admin-shell`），因此测试外壳只需提供
/// 主题与方向；「未注入返回动作」的默认路径由页面自行回退。
Widget systemPageHarness({
  RuntimeFactsSource? factsSource,
  VoidCallback? onBack,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: AppTheme.of(brightness),
    home: Builder(
      builder: (BuildContext context) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: textScale == 1.0
              ? media
              : media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: AdminSystemPage(factsSource: factsSource, onBack: onBack),
        );
      },
    ),
  );
}
