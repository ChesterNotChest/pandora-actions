import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/shared/avatar/avatar_repository.dart';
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

  testWidgets('fallbackBackgroundColor默认保持butter且首页可覆写', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository();
    await pumpAvatar(
      tester,
      avatar: UserAvatar(userId: '7', name: '顾', repository: repo),
    );
    expect(
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundColor,
      AppColors.light.butter,
    );

    await pumpAvatar(
      tester,
      avatar: UserAvatar(
        userId: '7',
        name: '顾',
        repository: repo,
        fallbackBackgroundColor: const Color(0xFFFFDDA2),
      ),
    );
    expect(
      tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundColor,
      const Color(0xFFFFDDA2),
    );
  });

  testWidgets('userId变化且新futurepending时不保留旧snapshot', (tester) async {
    final _GatedAvatarRepository repo = _GatedAvatarRepository()
      ..data['7'] = testAvatarPng();
    await pumpAvatar(
      tester,
      avatar: UserAvatar(userId: '7', name: '顾', repository: repo),
    );
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );

    repo.gates['8'] = Completer<Uint8List?>();
    await pumpAvatar(
      tester,
      avatar: UserAvatar(userId: '8', name: '李', repository: repo),
      settle: false,
    );
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(find.text('李'), findsOneWidget);
    expect(find.text('顾'), findsNothing);

    repo.gates['8']!.complete(testAvatarPng());
    await tester.pump();
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.text('李'), findsNothing);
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

  testWidgets('销毁后不再响应端口通知', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository();
    await pumpAvatar(
      tester,
      avatar: UserAvatar(userId: '7', name: '张三', repository: repo),
    );
    final int before = repo.readIds.length;

    await tester.pumpWidget(const SizedBox.shrink());
    repo.put('7', testAvatarPng());
    await tester.pump();

    expect(repo.readIds.length, before, reason: '销毁后不应再订阅端口通知');
    expect(tester.takeException(), isNull);
  });

  testWidgets('未接线端口回退姓名首字且不报错', (tester) async {
    await pumpAvatar(
      tester,
      avatar: const UserAvatar(
        userId: '7',
        name: '张三',
        repository: UnavailableAvatarRepository(),
      ),
    );

    expect(find.text('张'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('同一端口广播时多个已挂载头像一起刷新', (tester) async {
    final FakeAvatarRepository repo = FakeAvatarRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              UserAvatar(userId: '7', name: '张三', repository: repo),
              UserAvatar(userId: '8', name: '李四', repository: repo),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);

    repo.put('7', testAvatarPng());
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);

    repo.put('8', testAvatarPng());
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsNWidgets(2));
  });
}

class _GatedAvatarRepository implements AvatarRepository {
  final Map<String, Uint8List?> data = <String, Uint8List?>{};
  final Map<String, Completer<Uint8List?>> gates =
      <String, Completer<Uint8List?>>{};
  final ChangeNotifier _updates = ChangeNotifier();

  @override
  Listenable get updates => _updates;

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) {
    final Completer<Uint8List?>? gate = gates[userId];
    if (gate != null) return gate.future;
    return Future<Uint8List?>.value(data[userId]);
  }

  @override
  Future<Uint8List> uploadOwn(Uint8List bytes) async => bytes;

  @override
  void put(String userId, Uint8List bytes) {
    data[userId] = bytes;
    _updates.notifyListeners();
  }

  @override
  void invalidate(String userId) {
    data.remove(userId);
    _updates.notifyListeners();
  }
}
