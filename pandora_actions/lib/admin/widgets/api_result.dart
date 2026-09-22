// 带前缀引入：本文件只借 `chopper.Response` 这一个类型，不加前缀会把 chopper
// 的全部名字摊进来，与生成物里的同形名字相撞的风险不值得冒。
import 'package:chopper/chopper.dart' as chopper;

/// 契约响应的统一取用。
///
/// 每个接口的响应类型都不同（`ApiResponseListUserSummary`、`ApiResponseTaskView`
/// …），但形状完全一样 —— 都有 `success` / `data` / `error`。生成物是派生物、
/// 不手工改动（见 `lib/core/api/api_client.dart` 的说明），也就没法给它抽一个
/// 公共父类，故这里按 `dynamic` 取一次：类型差异只出现在本文件，不必在每个
/// 调用点重写一遍。
extension ApiBody<B> on chopper.Response<B> {
  /// 本次调用是否成功。
  ///
  /// 以服务端给的 `success` 为准，不能拿「有没有 data」当判据 —— 成功的写操作
  /// （如启用人员）返回的正是 `data: null`。
  bool get ok {
    final body = this.body;
    return body != null && (body as dynamic).success == true;
  }

  /// 成功后取数据，按接口自己的类型。
  T? data<T>() {
    final body = this.body;
    return body == null ? null : (body as dynamic).data as T?;
  }

  /// 失败时给人看的一句话。
  ///
  /// 文案一律用服务端给的那句 —— 它知道是哪一步没通过（越权、重名、负责人
  /// 不在本部门…）。客户端只兜两种情况：响应里没有 error，以及压根没连上。
  String get failure {
    final body = this.body;
    final message = body == null ? null : (body as dynamic).error?.message;
    if (message is String && message.isNotEmpty) return message;
    return '请求失败（HTTP $statusCode）';
  }
}
