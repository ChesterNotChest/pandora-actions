import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/widgets/login_form.dart';

/// 管理端登录页。
///
/// 表单本体是 [LoginForm] —— 与员工端**共用的唯一实现**（见
/// openspec/specs/client-entrypoints 的「共用界面元素的单一实现」）。
/// 本页只负责管理端的部分：外壳与提交后的去向。
///
/// 两端共用同一套认证接口，但入口与路由各自独立：管理端走 `lib/main_admin.dart`
/// → `lib/admin/admin_app.dart`，员工端走自己的那一套。
///
/// **不在登录处拦非管理员**：规格没有「只有管理员能进管理端」这一条，
/// access-control 的矩阵里除人员增删外，各职位对任务、部门、用户的「看」
/// 都是放行的，部门老总还能改自己负责的部门。按角色把人挡在门外，等于在客户端
/// 发明一条规格没有的规则 —— 谁不能做什么，由服务端在每次调用时判定。
class AdminLoginPage extends StatelessWidget {
  const AdminLoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LoginForm(
        title: 'Pandora Actions',
        subtitle: '管理端',
        // 登录成功后由 admin_app.dart 的 redirect 自动跳转，此处不必导航。
        onSubmit: (username, password) =>
            SessionScope.of(context).login(username, password),
      ),
    );
  }
}
