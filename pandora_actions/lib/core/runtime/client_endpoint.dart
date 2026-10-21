/// 客户端入口标识：员工端与管理端。
///
/// 会话存储、运行时信息与准入判定都按端隔离；一个端的状态不得影响另一端。
enum ClientEndpoint {
  field(
    displayName: '员工端',
    storageNamespace: 'field',
    appTitle: 'Pandora Actions',
    defaultWebBaseHref: '/',
  ),
  admin(
    displayName: '管理端',
    storageNamespace: 'admin',
    appTitle: 'Pandora Actions · 管理后台',
    // 必须与 pandora_server 的挂载路径一致；两处成对修改。
    // 见 standard--backend-admin-web-hosting。
    defaultWebBaseHref: '/admins/',
  );

  const ClientEndpoint({
    required this.displayName,
    required this.storageNamespace,
    required this.appTitle,
    required this.defaultWebBaseHref,
  });

  /// 界面展示名（仅用于运行时信息与提示，不用作页眉栏目名）。
  final String displayName;

  /// 本机存储命名空间，保证两端会话互不覆盖。
  final String storageNamespace;

  /// 窗口标题。
  final String appTitle;

  /// Web 产物默认基础路径（仅 Web 使用；原生端不适用）。
  final String defaultWebBaseHref;

  bool get isAdmin => this == ClientEndpoint.admin;

  static ClientEndpoint? tryParse(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
