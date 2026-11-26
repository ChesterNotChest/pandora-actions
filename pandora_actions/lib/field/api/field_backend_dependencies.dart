import 'package:pandora_actions/core/runtime/runtime_scope.dart';

import 'backend_api_field_api.dart';
import 'field_data_sources.dart';
import '../splash/field_home_preload.dart';

/// 员工端生产装配：共享 `BackendApi` → 员工端领域适配器。
///
/// 只在入口运行时配置了合法 `PANDORA_API_BASE_URL` 时创建；否则返回 null，
/// 页面继续使用各自的显式不可用默认实现，不伪造数据。凭据始终从共享
/// `RuntimeHandle.session` 读取。
class FieldBackendDependencies {
  FieldBackendDependencies._(this.api, this.dataSources, this._preload);
  final FieldHomePreload? _preload;

  final BackendApiFieldApi api;
  final FieldDataSources dataSources;

  static FieldBackendDependencies? tryCreate(
    RuntimeHandle runtime, {
    bool preloadHome = false,
  }) {
    if (runtime.info.apiBaseUrl == null) return null;
    try {
      final BackendApiFieldApi api = BackendApiFieldApi(runtime);
      final sources = FieldDataSources.fromApi(api, time: runtime.businessTime);
      final preload = preloadHome
          ? FieldHomePreload(sources, runtime.businessTime)
          : null;
      return FieldBackendDependencies._(
        api,
        preload?.sources ?? sources,
        preload,
      );
    } on Object {
      // 后端地址不完整等运行时不满足条件：失败关闭，页面走显式不可用。
      return null;
    }
  }

  void dispose() {
    _preload?.dispose();
    api.close();
  }
}
