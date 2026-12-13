import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_gateway.dart';
import 'package:pandora_actions/field/features/notifications/push/notification_push_taps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(MethodChannelEmasPushGateway.methodChannelName);
  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'notificationsEnabled':
              return true;
            case 'requestPermission':
              return true;
            case 'registerAndBind':
              return <String, Object?>{'deviceId': 'device-1', 'bound': true};
            case 'unbindAndClear':
              return null;
            case 'consumePendingTap':
              return '7:101';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('成功路径按协议读写', () async {
    final gateway = MethodChannelEmasPushGateway(supported: true);

    expect(await gateway.notificationsEnabled(), isTrue);
    expect(await gateway.requestPermission(), isTrue);
    final binding = await gateway.registerAndBind('7');
    expect(binding.deviceId, 'device-1');
    expect(binding.bound, isTrue);
    await gateway.unbindAndClear();
    expect(await gateway.consumePendingTap(), '7:101');

    expect(calls.map((c) => c.method), <String>[
      'notificationsEnabled',
      'requestPermission',
      'registerAndBind',
      'unbindAndClear',
      'consumePendingTap',
    ]);
    expect(calls[2].arguments, <String, Object?>{'account': '7'});
  });

  test('平台异常映射为可分类失败', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'register_failed', message: 'boom');
        });
    final gateway = MethodChannelEmasPushGateway(supported: true);

    await expectLater(
      gateway.registerAndBind('7'),
      throwsA(
        isA<EmasPushFailure>().having(
          (failure) => failure.kind,
          'kind',
          EmasPushFailureKind.registerFailed,
        ),
      ),
    );
  });

  test('非法账号在通道前被拒绝', () async {
    final gateway = MethodChannelEmasPushGateway(supported: true);

    await expectLater(
      gateway.registerAndBind('  '),
      throwsA(
        isA<EmasPushFailure>().having(
          (failure) => failure.kind,
          'kind',
          EmasPushFailureKind.invalidAccount,
        ),
      ),
    );
    expect(calls, isEmpty);
  });

  test('非Android平台不调用通道', () async {
    final gateway = MethodChannelEmasPushGateway(supported: false);

    expect(gateway.supported, isFalse);
    expect(await gateway.notificationsEnabled(), isFalse);
    expect(await gateway.consumePendingTap(), isNull);
    await gateway.unbindAndClear();
    expect(calls, isEmpty);
  });

  test('payload格式只接受ownerId与notificationId', () {
    expect(
      NotificationPushTapTarget.tryParse('7:101')?.location,
      '/notifications/101',
    );
    expect(
      NotificationPushTapTarget.tryParse('a:b:101')?.ownerUserId,
      'a:b',
      reason: 'ownerId 允许含分隔符，只有最后一段是通知 id',
    );
    expect(NotificationPushTapTarget.tryParse('7:'), isNull);
    expect(NotificationPushTapTarget.tryParse(':101'), isNull);
    expect(NotificationPushTapTarget.tryParse('7:abc'), isNull);
    expect(NotificationPushTapTarget.tryParse('7:-1'), isNull);
    expect(NotificationPushTapTarget.tryParse(null), isNull);
  });
}
