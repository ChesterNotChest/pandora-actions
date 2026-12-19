import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/cheerful_art.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/login/shared_login_page.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'fakes.dart';

void main() {
  /// 组装被测页面：通过 RuntimeScope 注入会话控制器（生产接线方式）。
  Widget host({
    LoginVariant variant = LoginVariant.field,
    required AuthSessionController controller,
    void Function(AuthSession session)? onAuthenticated,
    Size surface = const Size(400, 800),
    double textScale = 1,
    double keyboardInset = 0,
    ThemeData? theme,
  }) {
    final handle = RuntimeHandle(
      info: RuntimeInfo.resolve(
        endpoint: controller.endpoint,
        defines: const <String, String>{},
        isWeb: false,
        isRelease: false,
        isProfile: false,
        startedAt: DateTime(2026, 11, 1),
      ),
      authRepository: controller.repository,
      session: controller,
      sessionStore: controller.store,
    );
    return MaterialApp(
      theme: theme,
      home: RuntimeScope(
        handle: handle,
        child: MediaQuery(
          data: MediaQueryData(
            size: surface,
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardInset),
          ),
          child: SharedLoginPage(
            variant: variant,
            sessionController: controller,
            onAuthenticated: onAuthenticated,
          ),
        ),
      ),
    );
  }

  Future<void> setSurface(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  /// 有限 pump：输入字段会持续闪烁光标（ticker 不停），
  /// 此时用 pumpAndSettle 可能永不收敛，因此只推进固定帧数。
  Future<void> settleForm(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  AuthSessionController controllerWith({
    ClientEndpoint endpoint = ClientEndpoint.field,
    FakeAuthRepository? repository,
    FailingSessionStore? store,
  }) {
    final controller = AuthSessionController(
      endpoint: endpoint,
      repository: repository ?? FakeAuthRepository(endpoint: endpoint),
      store: store ?? FailingSessionStore(),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets('管理端共享登录布局', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = controllerWith(endpoint: ClientEndpoint.admin);
    for (final theme in [
      AppTheme.of(Brightness.light, palette: AppColors.adminLight),
      AppTheme.dark(),
    ]) {
      await tester.pumpWidget(
        host(variant: LoginVariant.admin, controller: controller, theme: theme),
      );
      await tester.pumpAndSettle();
      expect(find.text('PANDORA\nACTIONS'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(LoginKeys.brandWhitespace)).right,
        lessThan(tester.getRect(find.byKey(LoginKeys.card)).left),
      );
      expect(
        tester.getSize(find.byKey(LoginKeys.usernameField)).height,
        tester.getSize(find.byKey(LoginKeys.passwordField)).height,
      );
      expect(find.byType(Form), findsOneWidget);
    }
  });
  testWidgets('管理端登录正文不超过现有标题字号', (tester) async {
    await setSurface(tester, const Size(1280, 800));
    final controller = controllerWith(endpoint: ClientEndpoint.admin);
    await tester.pumpWidget(
      host(
        variant: LoginVariant.admin,
        controller: controller,
        surface: const Size(1280, 800),
        theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
      ),
    );
    await settleForm(tester);
    final title = tester.widget<Text>(find.text('管理端登录'));
    final titleSize = title.style!.fontSize!;
    expect(
      titleSize,
      Theme.of(tester.element(find.text('管理端登录')))
          .textTheme
          .headlineMedium!
          .fontSize,
    );
    for (final element
        in find
            .descendant(
              of: find.byType(SharedLoginPage),
              matching: find.byType(Text),
            )
            .evaluate()) {
      final text = element.widget as Text;
      final size = DefaultTextStyle.of(element).style
          .merge(text.style)
          .fontSize;
      if (size != null) {
        expect(size, lessThanOrEqualTo(titleSize), reason: text.data);
      }
    }
  });

  group('员工端登录布局（品牌留白）', () {
    testWidgets('常规竖屏上方留白，卡片整体下移，上方为连续留白且无占位素材或文字', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith();

      await tester.pumpWidget(
        host(controller: controller, surface: const Size(400, 800)),
      );
      await tester.pumpAndSettle();

      final card = tester.getRect(find.byKey(LoginKeys.card));
      final brand = tester.getRect(find.byKey(LoginKeys.brandWhitespace));

      expect(card.top, greaterThanOrEqualTo(800 * 0.28));
      expect(card.center.dy, greaterThan(400), reason: '表单应位于页面中下部');
      expect(brand.height, greaterThan(150), reason: '上方应保留连续品牌区域');

      // 留白区只占位：无图片、无占位框、无「Logo」文字。
      expect(
        find.descendant(
          of: find.byKey(LoginKeys.brandWhitespace),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(LoginKeys.brandWhitespace),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(
        find.textContaining(RegExp('logo', caseSensitive: false)),
        findsNothing,
      );
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('软键盘展开时留白收缩且表单可滚动，字段与提交始终可达', (tester) async {
      await setSurface(tester, const Size(400, 520));
      final controller = controllerWith();

      await tester.pumpWidget(
        host(
          controller: controller,
          surface: const Size(400, 520),
          keyboardInset: 320,
        ),
      );
      await tester.pumpAndSettle();

      final brand = tester.getRect(find.byKey(LoginKeys.brandWhitespace));
      expect(brand.height, lessThanOrEqualTo(24));

      final scrollable = find.descendant(
        of: find.byKey(LoginKeys.formScroll),
        matching: find.byType(Scrollable),
      );
      expect(
        tester
            .state<ScrollableState>(scrollable.first)
            .position
            .maxScrollExtent,
        greaterThan(0),
        reason: '键盘展开后表单必须可滚动',
      );

      await tester.ensureVisible(find.byKey(LoginKeys.usernameField));
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'zhangsan');
      await tester.ensureVisible(find.byKey(LoginKeys.passwordField));
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'secret');
      await tester.ensureVisible(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(find.byKey(LoginKeys.submitButton), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '小屏 + 键盘不得溢出');
    });

    testWidgets('小屏键盘展开时字段错误可滚动查看且不提交', (tester) async {
      await setSurface(tester, const Size(400, 520));
      final repository = FakeAuthRepository();
      final controller = controllerWith(repository: repository);

      await tester.pumpWidget(
        host(
          controller: controller,
          surface: const Size(400, 520),
          keyboardInset: 320,
        ),
      );
      await tester.ensureVisible(find.byKey(LoginKeys.submitButton));
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      for (final message in ['请输入账号', '请输入密码']) {
        final error = find.text(message);
        expect(error, findsOneWidget);
        await tester.ensureVisible(error);
        await tester.pumpAndSettle();
        expect(
          tester
              .getRect(error)
              .overlaps(tester.getRect(find.byKey(LoginKeys.formScroll))),
          isTrue,
        );
      }
      expect(repository.loginCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('文字放大到 2 倍时不溢出且操作可达', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith();

      await tester.pumpWidget(
        host(
          controller: controller,
          surface: const Size(400, 800),
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();

      final brand = tester.getRect(find.byKey(LoginKeys.brandWhitespace));
      expect(brand.height, lessThanOrEqualTo(24));

      await tester.ensureVisible(find.byKey(LoginKeys.submitButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('管理端变体不套用员工端下移位置', (tester) async {
      await setSurface(tester, const Size(1200, 800));
      final controller = controllerWith(endpoint: ClientEndpoint.admin);

      await tester.pumpWidget(
        host(
          variant: LoginVariant.admin,
          controller: controller,
          surface: const Size(1200, 800),
        ),
      );
      await tester.pumpAndSettle();

      final card = tester.getRect(find.byKey(LoginKeys.card));
      expect(
        tester.getRect(find.byKey(LoginKeys.brandWhitespace)).right,
        lessThan(card.left),
      );
      expect(card.width, lessThanOrEqualTo(LoginLayoutSpec.admin.maxCardWidth));
      expect(find.text('管理端登录'), findsOneWidget);
    });
  });

  group('登录交互与状态', () {
    testWidgets('渲染与输入期间不发起任何后端请求', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final repository = FakeAuthRepository();
      final controller = controllerWith(repository: repository);

      await tester.pumpWidget(host(controller: controller));
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'u');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'p');
      await tester.pump();

      expect(repository.loginCalls, 0);
      expect(repository.refreshCalls, 0);
      expect(repository.logoutCalls, 0);
    });

    testWidgets('空表单提交给出字段错误且不调用后端', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final repository = FakeAuthRepository();
      final controller = controllerWith(repository: repository);

      await tester.pumpWidget(host(controller: controller));
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(find.text('请输入账号'), findsOneWidget);
      expect(find.text('请输入密码'), findsOneWidget);
      expect(repository.loginCalls, 0);
    });

    testWidgets('未连接后端时提交后如实报告不可用，且不触发登录成功回调', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith(
        repository: FakeAuthRepository(
          loginFailure: const UnavailableAuthRepository(reason: '鉴权适配器未接入')
              .loginFailure,
        ),
      );
      var authenticated = 0;

      await tester.pumpWidget(
        host(controller: controller, onAuthenticated: (_) => authenticated++),
      );
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'u');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'p');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(find.byKey(LoginKeys.errorRegion), findsOneWidget);
      expect(find.text('登录暂时不可用，请稍后重试。'), findsOneWidget);
      // 实现细节不得出现在界面上。
      expect(find.textContaining('契约'), findsNothing);
      expect(find.textContaining('适配器'), findsNothing);
      expect(authenticated, 0);
      expect(controller.isSignedIn, isFalse);
    });

    testWidgets('提交中禁止重复提交并显示进度', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final repository = FakeAuthRepository(
        loginDelay: const Duration(milliseconds: 300),
      );
      final controller = controllerWith(repository: repository);

      await tester.pumpWidget(host(controller: controller));
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'u');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'p');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.descendant(
          of: find.byKey(LoginKeys.submitButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
        reason: '提交中必须显示进度',
      );

      await tester.tap(find.byKey(LoginKeys.submitButton));
      await tester.pump(const Duration(milliseconds: 400));
      expect(repository.loginCalls, 1, reason: '重复提交必须被忽略');

      await settleForm(tester);
    });

    testWidgets('登录成功后回到外壳，并写入本机会话', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final store = FailingSessionStore();
      final controller = controllerWith(store: store);
      AuthSession? received;

      await tester.pumpWidget(
        host(controller: controller, onAuthenticated: (s) => received = s),
      );
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'zhangsan');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'secret');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(received?.user.username, 'zhangsan');
      expect(store.stored, isNotNull);
      expect(find.byKey(LoginKeys.errorRegion), findsNothing);
      expect(find.byKey(LoginKeys.signedInNotice), findsOneWidget);
    });

    testWidgets('密码默认遮蔽，切换后才显示明文', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith();

      await tester.pumpWidget(host(controller: controller));
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'secret');
      await tester.pump();

      final editable = find.descendant(
        of: find.byKey(LoginKeys.passwordField),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).obscureText, isTrue);
      // 值仍在输入框内，但不得由任何普通文本控件渲染出明文。
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Text && widget.data == 'secret',
        ),
        findsNothing,
      );

      // 切换后才显示明文：这是可见性开关的真实行为。
      await tester.tap(find.byTooltip('显示密码'));
      await tester.pump();
      expect(tester.widget<EditableText>(editable).obscureText, isFalse);

      await tester.tap(find.byTooltip('隐藏密码'));
      await tester.pump();
      expect(tester.widget<EditableText>(editable).obscureText, isTrue);
    });

    testWidgets('登录成功但本机保存失败时展示警告而非静默', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith(
        store: FailingSessionStore(
          writeFailure: AppFailure.storage(message: '本机登录状态保存失败，重启后需要重新登录。'),
        ),
      );

      await tester.pumpWidget(host(controller: controller));
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'u');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'p');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(find.byKey(LoginKeys.warningRegion), findsOneWidget);
      expect(find.textContaining('本机登录状态保存失败'), findsOneWidget);
      expect(controller.isSignedIn, isTrue);
    });

    testWidgets('管理端准入被拒时提示无资格且不回调成功', (tester) async {
      await setSurface(tester, const Size(400, 800));
      final controller = controllerWith(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(
          endpoint: ClientEndpoint.admin,
          loginFailure: AppFailure.admissionDenied(),
        ),
      );
      var authenticated = 0;

      await tester.pumpWidget(
        host(
          variant: LoginVariant.admin,
          controller: controller,
          onAuthenticated: (_) => authenticated++,
        ),
      );
      await tester.enterText(find.byKey(LoginKeys.usernameField), 'staff');
      await tester.enterText(find.byKey(LoginKeys.passwordField), 'p');
      await tester.tap(find.byKey(LoginKeys.submitButton));
      await settleForm(tester);

      expect(find.text('没有管理端登录资格。'), findsOneWidget);
      expect(authenticated, 0);
      expect(controller.canEnterAdminWorkspace, isFalse);
    });

    testWidgets('缺少运行时会话上下文时立即给出普通不可用提示', (tester) async {
      await setSurface(tester, const Size(400, 800));

      // 既不注入 controller，也没有 RuntimeScope：只能明确报告不可用。
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(400, 800)),
            child: SharedLoginPage(variant: LoginVariant.field),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('登录暂时不可用，请稍后重试。'), findsOneWidget);
      expect(find.textContaining('RuntimeScope'), findsNothing);
      // 没有会话上下文时不得发起登录：按钮处于禁用态。
      expect(
        tester
            .widget<PaperButton>(find.byKey(LoginKeys.submitButton))
            .onPressed,
        isNull,
      );
    });
  });

  testWidgets('classic登录仍保留上方连续留白', (tester) async {
    await setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      host(
        controller: controllerWith(),
        theme: FieldVisualStyle.classic.theme(Brightness.light),
      ),
    );
    await settleForm(tester);
    expect(
      tester.getSize(find.byKey(LoginKeys.brandWhitespace)).height,
      greaterThan(200),
    );
    expect(find.byType(CheerfulArt), findsNothing);
    expect(find.text('Logo'), findsNothing);
    expect(tester.getTopLeft(find.byKey(LoginKeys.card)).dy, greaterThan(200));
  });
  testWidgets('键盘与小屏适配，双风格小屏大字键盘下字段错误和提交均可达', (tester) async {
    await setSurface(tester, const Size(320, 640));
    for (final style in FieldVisualStyle.values) {
      for (final scale in [1.5, 2.0]) {
        await tester.pumpWidget(
          host(
            controller: controllerWith(),
            theme: style.theme(Brightness.light),
            surface: const Size(320, 640),
            textScale: scale,
            keyboardInset: 220,
          ),
        );
        await settleForm(tester);
        expect(find.byType(CheerfulArt), findsNothing);
        await tester.ensureVisible(find.byKey(LoginKeys.submitButton));
        await settleForm(tester);
        await tester.tap(find.byKey(LoginKeys.submitButton));
        await settleForm(tester);
        expect(find.text('请输入账号'), findsOneWidget);
        expect(find.text('请输入密码'), findsOneWidget);
        for (final key in [
          LoginKeys.usernameField,
          LoginKeys.passwordField,
          LoginKeys.submitButton,
        ]) {
          await tester.ensureVisible(find.byKey(key));
          await settleForm(tester);
          expect(find.byKey(key).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
  testWidgets('新风格登录装饰与共享逻辑，cheerful员工登录装饰与管理端隔离且失败关闭', (tester) async {
    await setSurface(tester, const Size(390, 844));
    var successes = 0;
    final repo = FakeAuthRepository(loginFailure: AppFailure.network());
    final c = controllerWith(repository: repo);
    await tester.pumpWidget(
      host(
        controller: c,
        theme: FieldVisualStyle.cheerful.theme(Brightness.light),
        onAuthenticated: (_) => successes++,
      ),
    );
    await settleForm(tester);
    expect(find.byType(CheerfulArt), findsOneWidget);
    expect(find.byType(SharedLoginPage), findsOneWidget);
    await tester.enterText(find.byKey(LoginKeys.usernameField), 'demo');
    await tester.enterText(find.byKey(LoginKeys.passwordField), 'demo');
    await tester.ensureVisible(find.byKey(LoginKeys.submitButton));
    await tester.tap(find.byKey(LoginKeys.submitButton));
    await settleForm(tester);
    expect(repo.loginCalls, 1);
    expect(successes, 0);
    expect(find.byKey(LoginKeys.errorRegion), findsOneWidget);
    await tester.pumpWidget(
      host(
        variant: LoginVariant.admin,
        controller: controllerWith(endpoint: ClientEndpoint.admin),
        theme: AppTheme.of(Brightness.light, palette: AppColors.adminLight),
      ),
    );
    await settleForm(tester);
    expect(find.byType(SharedLoginPage), findsOneWidget);
    expect(find.byType(CheerfulArt), findsNothing);
    expect(
      tester.getSize(find.byKey(LoginKeys.brandWhitespace)).height,
      lessThan(100),
    );
  });
}
