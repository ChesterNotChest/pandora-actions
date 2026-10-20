/// 任务文本的统一 UTF-16 码元上限。
///
/// 后端校验使用 Java `String.length`，Dart 的 `String.length` 同为 UTF-16
/// 码元数。前端必须用同一口径显示与校验；Flutter `TextField.maxLength` 默认
/// 按可见字素计数，会把 emoji 算成 1 个而 Java/Dart 算 2 个，因此任务表单
/// **不设置** `maxLength`，只显示本类给出的计数并在提交时校验。
///
/// 本类也不提供截断函数：超出上限时保留用户原文，由字段错误阻止保存，
/// 绝不切掉半个代理对（surrogate pair）。
class TaskTextLimits {
  const TaskTextLimits._();

  /// 任务名称上限（UTF-16 码元）。
  static const int nameMax = 200;

  /// 任务详情上限（UTF-16 码元）。
  static const int detailMax = 20000;

  /// 名称计数：严格等于 Dart `String.length`。
  static int nameUsed(String value) => value.length;

  /// 详情计数：严格等于 Dart `String.length`。
  static int detailUsed(String value) => value.length;

  static bool nameOver(String value) => nameUsed(value) > nameMax;

  static bool detailOver(String value) => detailUsed(value) > detailMax;

  /// 名称栏持续显示的「已用/上限」。
  static String nameCounter(String value) => '${nameUsed(value)}/$nameMax';

  /// 详情栏持续显示的「已用/上限」（万位带千分位，与规格写法一致）。
  static String detailCounter(String value) =>
      '${_grouped(detailUsed(value))}/${_grouped(detailMax)}';

  /// 名称超限时的字段错误；未超限返回 null。
  static String? nameOverflowError(String value) =>
      nameOver(value) ? '任务名称最多 $nameMax 个字符，当前 ${nameUsed(value)} 个。' : null;

  /// 详情超限时的字段错误；未超限返回 null。
  static String? detailOverflowError(String value) => detailOver(value)
      ? '任务详情最多 ${_grouped(detailMax)} 个字符，'
            '当前 ${_grouped(detailUsed(value))} 个。'
      : null;

  static String _grouped(int value) {
    final String text = value.toString();
    final StringBuffer buffer = StringBuffer();
    for (int index = 0; index < text.length; index++) {
      if (index > 0 && (text.length - index) % 3 == 0) buffer.write(',');
      buffer.write(text[index]);
    }
    return buffer.toString();
  }
}
