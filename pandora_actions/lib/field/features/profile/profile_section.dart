import '../../navigation/field_routes.dart';

/// 「我的」页的页内分区。
///
/// 概览是 `/profile` 本体；`edit` 与 `password` 是**内部子页**：
/// 由页内在同一外壳内切换呈现（带返回），不新增底部顶层入口。
///
/// 若 `frontend--field-navigation` 要把它们接成真实路由，用同一页面即可：
/// `/profile/edit` → `FieldProfilePage(section: ProfileSection.edit)`，
/// 页面构造签名不变。
enum ProfileSection { overview, edit, password }

/// 「我的」页相关路径。
///
/// 路径的**唯一权威**是 `FieldRoutes`（frontend--field-navigation owner）
/// —— 它已公布 `/profile`、`/profile/edit`、`/profile/password`，
/// 并由 `ProfileSectionResolver` 映射到本页的 `section` 参数。
/// 这里只做转引，不另立第二份路径字面量。
class FieldProfileRoutes {
  const FieldProfileRoutes._();

  static String get profile => FieldRoutes.profile;

  /// 修改个人信息子页路径（由导航 owner 解析为 `ProfileSection.edit`）。
  static String get edit => FieldRoutes.profileEdit;

  /// 修改本人密码子页路径（由导航 owner 解析为 `ProfileSection.password`）。
  static String get password => FieldRoutes.profilePassword;
}
