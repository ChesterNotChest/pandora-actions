import 'package:flutter/material.dart';

import '../../core/session/session_scope.dart';
import '../../core/widgets/login_form.dart';

/// 员工端登录页。
///
/// 表单本体是 [LoginForm] —— 与管理端共用的唯一实现（见
/// openspec/specs/client-entrypoints 的「共用界面元素的单一实现」）。
/// 本页只负责员工端的部分：外壳与提交后的去向。
///
/// 账号由具备管理权限的内部人员建立，不开放自助注册 —— 见
/// openspec/specs/scope-boundaries。
class FieldLoginPage extends StatelessWidget {
  const FieldLoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LoginForm(
        title: 'Pandora Actions',
        subtitle: '员工端',
        // 登录成功后由 field_app.dart 的 redirect 自动跳转，此处不必导航。
        onSubmit: (username, password) =>
            SessionScope.of(context).login(username, password),
      ),
    );
  }
}
