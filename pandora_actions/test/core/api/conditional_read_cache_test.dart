import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/conditional_read_cache.dart';

void main() {
  test('账号会话键隔离', () {
    final cache = ConditionalReadCache();
    final a = cache.beginRequest('account-a:session-1:notifications:0');
    cache.write('account-a:session-1:notifications:0', a, '"a"', [1]);
    final otherAccount = cache.beginRequest(
      'account-b:session-1:notifications:0',
    );
    final otherSession = cache.beginRequest(
      'account-a:session-2:notifications:0',
    );
    expect(
      cache.read('account-b:session-1:notifications:0', otherAccount),
      isNull,
    );
    expect(
      cache.read('account-a:session-2:notifications:0', otherSession),
      isNull,
    );
    cache.clear();
    expect(cache.read('account-a:session-1:notifications:0', a), isNull);
    expect(
      cache.write('account-a:session-1:notifications:0', a, '"late"', [2]),
      isFalse,
    );
  });
  test('过期token读写均被拒绝', () {
    final cache = ConditionalReadCache();
    final old = cache.beginRequest('tasks');
    cache.write('tasks', old, '"old"', [1]);
    final current = cache.beginRequest('tasks');
    cache.write('tasks', current, '"new"', [2]);
    expect(cache.read('tasks', old), isNull);
    expect(cache.write('tasks', old, '"late"', [3]), isFalse);
    expect(cache.read('tasks', current)?.data, [2]);
    cache.clear();
    expect(cache.read('tasks', current), isNull);
    expect(cache.write('tasks', current, '"late"', [3]), isFalse);
  });

  test('主动完整读取后旧轮询304被拒', () {
    final cache = ConditionalReadCache();
    final seed = cache.beginRequest('tasks');
    cache.write('tasks', seed, '"old"', [1]);
    final poll = cache.beginRequest('tasks');
    expect(cache.read('tasks', poll)?.etag, '"old"');
    final refresh = cache.beginRequest('tasks');
    cache.write('tasks', refresh, '"new"', [2]);
    expect(cache.read('tasks', poll), isNull);
    expect(cache.write('tasks', poll, '"old"', [1]), isFalse);
    expect(cache.read('tasks', refresh)?.etag, '"new"');
    expect(cache.read('tasks', refresh)?.data, [2]);
  });
  test('查询分页键隔离', () {
    final cache = ConditionalReadCache(capacity: 2);
    final first = cache.beginRequest('account-a:tasks:page-0');
    cache.write('account-a:tasks:page-0', first, '"p0"', [0]);
    final second = cache.beginRequest('account-a:tasks:page-1');
    cache.write('account-a:tasks:page-1', second, '"p1"', [1]);
    expect(cache.read('account-a:tasks:page-0', first)?.data, [0]);
    final otherAccount = cache.beginRequest('account-b:tasks:page-0');
    expect(cache.read('account-b:tasks:page-0', otherAccount), isNull);
    cache.write('account-b:tasks:page-0', otherAccount, '"other"', [2]);
    expect(cache.read('account-a:tasks:page-1', second), isNull);
    expect(cache.read('account-a:tasks:page-0', first)?.etag, '"p0"');
    expect(cache.read('account-b:tasks:page-0', otherAccount)?.data, [2]);
  });

  test('淘汰表示不使在途请求失效，可以识别当前请求缺失缓存', () {
    final cache = ConditionalReadCache(capacity: 1);
    final seed = cache.beginRequest('a');
    expect(cache.write('a', seed, '"a"', [1]), isTrue);
    cache.finishRequest('a', seed);
    final poll = cache.beginRequest('a');
    expect(cache.read('a', poll)?.etag, '"a"');
    final other = cache.beginRequest('b');
    cache.write('b', other, '"b"', [2]);
    expect(cache.isCurrent('a', poll), isTrue);
    expect(cache.read('a', poll), isNull);
    expect(cache.write('a', poll, '"new"', [3]), isTrue);
  });

  test('旧请求结束不影响新代次，清会话使迟到读写失效', () {
    final cache = ConditionalReadCache();
    final old = cache.beginRequest('a');
    final current = cache.beginRequest('a');
    cache.finishRequest('a', old);
    expect(cache.isCurrent('a', current), isTrue);
    expect(cache.write('a', old, '"old"', [1]), isFalse);
    expect(cache.write('a', current, '"new"', [2]), isTrue);
    cache.clear();
    expect(cache.read('a', current), isNull);
    expect(cache.write('a', current, '"late"', [3]), isFalse);
  });
}
