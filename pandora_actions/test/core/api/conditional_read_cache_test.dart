import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/conditional_read_cache.dart';

void main() {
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
