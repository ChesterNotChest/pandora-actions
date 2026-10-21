import 'package:flutter/foundation.dart';

import '../time/business_time.dart';
import 'client_endpoint.dart';

/// 编译期注入的运行参数（`--dart-define=KEY=VALUE`）。
///
/// 空字符串表示未提供。**不得**把凭据类参数写入这里或界面：
/// 业务后端地址由部署期注入，凭据只存在于安全存储。
class RuntimeDefines {
  const RuntimeDefines._();

  static const String _defaultVersion = '1.0.0+11';

  /// 业务后端基地址；为空表示未配置（业务契约未就绪）。
  static const String apiBaseUrl = String.fromEnvironment(
    'PANDORA_API_BASE_URL',
  );

  static const String appVersion = String.fromEnvironment(
    'PANDORA_APP_VERSION',
    defaultValue: _defaultVersion,
  );

  /// 构建标识（如镜像 tag / CI 号），仅用于展示与验收记录。
  static const String buildLabel = String.fromEnvironment(
    'PANDORA_BUILD_LABEL',
  );

  /// Web 基础路径；默认取入口约定值（管理端 `/admins/`）。
  static const String baseHref = String.fromEnvironment('PANDORA_BASE_HREF');

  /// 渲染器标识；Web 默认 `canvaskit`。
  static const String renderer = String.fromEnvironment('PANDORA_RENDERER');

  /// 业务时区固定偏移（`±HH:MM`）；默认与后端 `BUSINESS_ZONE` 对齐为 `+08:00`。
  ///
  /// 这是构建配置，不向终端用户解释时区机制；非法值在启动时明确失败。
  static const String timeZone = String.fromEnvironment(
    'PANDORA_TIME_ZONE',
    defaultValue: BusinessTime.defaultConfig,
  );

  static const Map<String, String> all = <String, String>{
    'PANDORA_API_BASE_URL': apiBaseUrl,
    'PANDORA_APP_VERSION': appVersion,
    'PANDORA_BUILD_LABEL': buildLabel,
    'PANDORA_BASE_HREF': baseHref,
    'PANDORA_RENDERER': renderer,
    'PANDORA_TIME_ZONE': timeZone,
  };
}

/// 运行时信息的一行展示数据（供管理端系统信息类页面使用）。
@immutable
class RuntimeInfoRow {
  const RuntimeInfoRow(this.label, this.value);

  final String label;
  final String value;
}

/// 运行平台、构建模式、渲染器与入口配置的快照。
///
/// 该对象只承载与业务领域无关的运行时信息，不含任何凭据；
/// [safeDefines] 会再次过滤名称疑似凭据的注入项。
@immutable
class RuntimeInfo {
  const RuntimeInfo({
    required this.endpoint,
    required this.appName,
    required this.appVersion,
    required this.buildMode,
    required this.platformLabel,
    required this.rendererLabel,
    required this.startedAt,
    this.baseHref,
    this.buildLabel,
    this.apiBaseUrl,
    this.businessTimeZone = BusinessTime.defaultConfig,
    this.defines = const <String, String>{},
  });

  final ClientEndpoint endpoint;
  final String appName;
  final String appVersion;

  /// `release` / `profile` / `debug`。
  final String buildMode;

  /// `Web` 或平台名。
  final String platformLabel;

  /// Web 为所选渲染器（默认 `canvaskit`），原生为 `原生`。
  final String rendererLabel;

  final DateTime startedAt;

  /// Web 基础路径；原生为 null。
  final String? baseHref;

  final String? buildLabel;

  /// 业务后端基地址；null 表示未配置。
  final Uri? apiBaseUrl;

  /// 已规范化的业务时区偏移；默认 `+08:00`。
  final String businessTimeZone;

  final Map<String, String> defines;

  /// 业务时区统一编解码器。
  BusinessTime get businessTime => BusinessTime.parseOffset(businessTimeZone);

  bool get isReleaseBuild => buildMode == 'release';

  bool get hasApiBaseUrl => apiBaseUrl != null;

  String get endpointLabel => endpoint.displayName;

  /// 注入项中不含疑似凭据的可见部分（值为空的项不展示）。
  Map<String, String> get safeDefines => <String, String>{
    for (final entry in defines.entries)
      if (entry.value.isNotEmpty && !_looksLikeSecret(entry.key))
        entry.key: entry.value,
  };

  /// 可直接展示的运行时信息行。
  List<RuntimeInfoRow> get displayRows {
    final rows = <RuntimeInfoRow>[
      RuntimeInfoRow('入口', endpoint.displayName),
      RuntimeInfoRow('运行平台', platformLabel),
      RuntimeInfoRow('构建模式', buildMode),
      RuntimeInfoRow('渲染器', rendererLabel),
      RuntimeInfoRow('版本', appVersion),
    ];
    final label = buildLabel;
    if (label != null && label.isNotEmpty) {
      rows.add(RuntimeInfoRow('构建标识', label));
    }
    final href = baseHref;
    if (href != null && href.isNotEmpty) {
      rows.add(RuntimeInfoRow('基础路径', href));
    }
    rows.add(RuntimeInfoRow('后端地址', apiBaseUrl?.toString() ?? '未配置'));
    return rows;
  }

  /// 解析当前入口的运行时信息。
  ///
  /// 所有平台相关判断都以参数传入（默认取 `foundation` 的编译期常量），
  /// 因此可在测试中覆盖。
  static RuntimeInfo resolve({
    required ClientEndpoint endpoint,
    Map<String, String> defines = RuntimeDefines.all,
    bool isWeb = kIsWeb,
    bool isRelease = kReleaseMode,
    bool isProfile = kProfileMode,
    String? baseHref,
    Uri? pageUri,
    DateTime? startedAt,
  }) {
    final apiRaw = (defines['PANDORA_API_BASE_URL'] ?? '').trim();
    final versionRaw = (defines['PANDORA_APP_VERSION'] ?? '').trim();
    final labelRaw = (defines['PANDORA_BUILD_LABEL'] ?? '').trim();
    final hrefRaw = (defines['PANDORA_BASE_HREF'] ?? '').trim();
    final rendererRaw = (defines['PANDORA_RENDERER'] ?? '').trim();
    // 业务时区错误必须在启动时失败，不能静默退回默认值。
    final BusinessTime businessTime = BusinessTime.fromDefines(defines);
    // Web 与服务端一同发布时直接使用当前页面的源，避免默认构建永远无法
    // 登录。原生端仍由部署配置提供地址；显式配置始终优先，错误配置不回退。
    final browserUri = isWeb ? (pageUri ?? Uri.base) : null;
    final sameOrigin =
        browserUri != null &&
            (browserUri.scheme == 'http' || browserUri.scheme == 'https') &&
            browserUri.host.isNotEmpty
        ? Uri.parse(browserUri.origin)
        : null;

    final resolvedHref =
        baseHref ??
        (hrefRaw.isNotEmpty
            ? hrefRaw
            : (isWeb ? endpoint.defaultWebBaseHref : null));

    return RuntimeInfo(
      endpoint: endpoint,
      appName: endpoint.appTitle,
      appVersion: versionRaw.isNotEmpty
          ? versionRaw
          : RuntimeDefines._defaultVersion,
      buildMode: isRelease ? 'release' : (isProfile ? 'profile' : 'debug'),
      platformLabel: isWeb ? 'Web' : defaultTargetPlatform.name,
      rendererLabel: rendererRaw.isNotEmpty
          ? rendererRaw
          : (isWeb ? 'canvaskit' : '原生'),
      startedAt: startedAt ?? DateTime.now(),
      baseHref: resolvedHref,
      buildLabel: labelRaw.isNotEmpty ? labelRaw : null,
      apiBaseUrl: apiRaw.isEmpty ? sameOrigin : Uri.tryParse(apiRaw),
      businessTimeZone: businessTime.configLabel,
      defines: Map<String, String>.unmodifiable(defines),
    );
  }

  static const List<String> _secretKeyHints = <String>[
    'token',
    'secret',
    'password',
    'passwd',
    'credential',
    'key',
    'authorization',
    'cookie',
    'session',
  ];

  static bool _looksLikeSecret(String key) {
    final lower = key.toLowerCase();
    for (final hint in _secretKeyHints) {
      if (lower.contains(hint)) {
        return true;
      }
    }
    return false;
  }
}
