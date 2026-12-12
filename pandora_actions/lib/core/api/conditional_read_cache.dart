/// 条件读取只保存服务端确认的表示；令牌同时约束会话和同一查询的请求次序。
class ConditionalReadToken {
  const ConditionalReadToken._(this.generation, this.epoch);
  final int generation, epoch;
}

class ConditionalCacheEntry {
  const ConditionalCacheEntry(this.etag, this.data);
  final String etag;
  final dynamic data;
}

class ConditionalReadCache {
  ConditionalReadCache({this.capacity = 64}) : assert(capacity > 0);

  final int capacity;
  final _entries = <String, ConditionalCacheEntry>{};
  final _epochs = <String, int>{};
  int _generation = 0;
  int _nextEpoch = 0;

  ConditionalReadToken beginRequest(String key) {
    final epoch = ++_nextEpoch;
    _epochs[key] = epoch;
    return ConditionalReadToken._(_generation, epoch);
  }

  bool isCurrent(String key, ConditionalReadToken token) =>
      token.generation == _generation && _epochs[key] == token.epoch;

  ConditionalCacheEntry? read(String key, ConditionalReadToken token) {
    if (!isCurrent(key, token)) return null;
    final entry = _entries.remove(key);
    if (entry != null) _entries[key] = entry;
    return entry;
  }

  bool write(
    String key,
    ConditionalReadToken token,
    String? etag,
    dynamic data,
  ) {
    if (!isCurrent(key, token)) return false;
    _entries.remove(key);
    if (etag != null && etag.isNotEmpty) {
      _entries[key] = ConditionalCacheEntry(etag, data);
      while (_entries.length > capacity) {
        final oldest = _entries.keys.first;
        _entries.remove(oldest);
      }
    }
    return true;
  }

  /// 在请求结束后释放代次；不得移除同一 key 上更新的在途请求。
  void finishRequest(String key, ConditionalReadToken token) {
    if (isCurrent(key, token)) _epochs.remove(key);
  }

  void clear() {
    _generation++;
    _entries.clear();
    _epochs.clear();
  }
}
