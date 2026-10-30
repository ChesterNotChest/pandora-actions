import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/shared/avatar/user_avatar.dart';

import '../support/avatar_test_support.dart';

void main() {
  Future<void> pumpAvatar(
    WidgetTester tester, {
    required UserAvatar avatar,
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: Center(child: avatar)),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets('有认证头图字节时显示真实图片，未设置时回退姓名首字', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository(
      data: <String, dynamic>{'7': testAvatarPng()}.cast(),
    );
    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '张三',
        repository: repo,
        fallbackTextKey: const Key('fallback'),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('fallback')), findsNothing);

    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '8',
        name: '李四',
        repository: repo,
        fallbackTextKey: const Key('fallback'),
      ),
    );
    expect(find.byKey(const Key('fallback')), findsOneWidget);
    expect(find.text('李'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
  });

  testWidgets('读取失败回退文字，不显示破图', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository()
      ..readError = StateError('network');
    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '欧阳锋',
        repository: repo,
        fallbackTextKey: const Key('fallback'),
      ),
    );
    expect(find.text('欧'), findsOneWidget);
    expect(find.byKey(const Key('fallback')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refreshToken 变化读取上传后缓存；点击可更换头像', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository(
      data: <String, dynamic>{'7': testAvatarPng()}.cast(),
    );
    int taps = 0;
    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '张三',
        repository: repo,
        refreshToken: 1,
        onTap: () => taps++,
      ),
    );
    await tester.tap(find.byType(UserAvatar));
    await tester.pumpAndSettle();
    expect(taps, 1);

    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '张三',
        repository: repo,
        refreshToken: 2,
      ),
    );
    expect(repo.readIds.last, '7:cached');
  });

  testWidgets('上传中禁用重复点击并显示进度', (tester) async {
    int taps = 0;
    final FakeAvatarRepository repo = FakeAvatarRepository();
    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '张三',
        repository: repo,
        isUploading: true,
        onTap: () => taps++,
      ),
      settle: false,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(UserAvatar));
    await tester.pump();
    expect(taps, 0);
  });
}
