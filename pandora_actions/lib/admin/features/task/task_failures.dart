import 'package:flutter/foundation.dart';

/// 任务模块可预期的失败族。
///
/// 取值对应 `backend--task` 的稳定错误码族（`VALIDATION_FAILED` / `NOT_FOUND` /
/// `FORBIDDEN` / `STATE_CONFLICT` / `INTERNAL_ERROR`），另加前端两类真实情况：
/// [unavailable]（尚未接入业务后端，见 [BackendUnavailable]）与 [network]。
///
/// 这里不是 API DTO，不参与序列化：真实适配层负责把服务端响应映射到本枚举。
enum TaskFailureCode {
  /// 取值越界、必填缺失、起止时间非法。
  validation,

  /// 按标识读取不存在的任务。
  notFound,

  /// 已认证但无权限（与「不存在」保持可区分）。
  forbidden,

  /// 登录状态失效（401）；仍应触发共享会话清理，不等同于普通 403。
  unauthenticated,

  /// 管理端准入被服务端拒绝（403 + adminAdmission=DENIED）。
  admissionDenied,

  /// 审核非待审核任务、终止非进行中任务、一般编辑改写状态、并发审核。
  stateConflict,

  /// 持久化或事务失败。
  internalError,

  /// 未接入真实后端。
  unavailable,

  /// 网络不可达或超时。
  network,

  /// 未映射的未知失败。
  unknown,
}

/// 任务操作的失败。
///
/// 页面**只**依据本类型给出文字，不用颜色或图标单独表意；无权限文案不枚举
/// 无权对象（`backend--role-permission`）。
@immutable
class TaskFailure implements Exception {
  const TaskFailure(
    this.code,
    this.message, {
    this.fieldErrors = const <String, String>{},
    this.partialSaved = false,
    this.writeConfirmed = false,
  }) : assert(
         !(partialSaved && writeConfirmed),
         'partialSaved 与 writeConfirmed 不能同时为真',
       );

  final TaskFailureCode code;

  /// 失败说明。无权限时必须是统一文案，不包含对象存在性、名称、数量或归属。
  final String message;

  /// 字段级失败说明（`VALIDATION_FAILED` 指明失败字段时使用）。
  final Map<String, String> fieldErrors;

  /// 第一阶段（任务内容/重提）已由成功响应确认，随后的关联人员替换失败。
  ///
  /// 只用于「内容已保存、关联人员未完成」的部分提交；不得用于首次写入失败。
  final bool partialSaved;

  /// 写入已由成功响应确认，但之后的姓名/职位目录读取或展示映射失败。
  ///
  /// 这仍然是「已保存」，不能显示成「数据没有变更」；与 [partialSaved] 分开，
  /// 因为后者还有第二个写请求未完成。
  final bool writeConfirmed;

  /// 未接入真实后端：不是空结果，也不是成功。
  bool get isUnavailable => code == TaskFailureCode.unavailable;

  /// 权限不足与「不存在」语义不同，页面对两者给出不同文字。
  bool get isForbidden => code == TaskFailureCode.forbidden;

  bool get isNotFound => code == TaskFailureCode.notFound;

  /// 部分提交的固定用户文案。
  static const String partialSavedMessage = '任务内容已保存，关联人员更新未完成，请核对后重试。';

  /// 面向用户的文字：明确、可读、不泄露无权对象。
  String get displayMessage {
    if (partialSaved) {
      return partialSavedMessage;
    }
    if (writeConfirmed) {
      switch (code) {
        case TaskFailureCode.unauthenticated:
          return '任务已保存，但登录状态已失效，暂时无法刷新显示；请重新登录后核对任务。';
        case TaskFailureCode.forbidden:
          return '任务已保存，但当前账号没有读取人员资料的权限，暂时无法刷新显示；请核对任务列表。';
        case TaskFailureCode.network:
          return '任务已保存，但人员资料读取网络失败，暂时无法刷新显示；请稍后刷新核对。';
        default:
          return '任务已保存，但人员资料读取失败，暂时无法刷新显示；请稍后刷新核对。';
      }
    }
    switch (code) {
      case TaskFailureCode.validation:
        return message.isEmpty ? '提交的内容不合法，请按提示修改后重试。' : message;
      case TaskFailureCode.notFound:
        return '该任务不存在或已被移除。';
      case TaskFailureCode.forbidden:
        return '没有执行该操作的权限。';
      case TaskFailureCode.unauthenticated:
        return '登录状态已失效，请重新登录后再试。';
      case TaskFailureCode.admissionDenied:
        return '管理端准入已失效，请重新登录。';
      case TaskFailureCode.stateConflict:
        return message.isEmpty ? '任务状态已被其他操作改变，请重新读取后再试。' : message;
      case TaskFailureCode.internalError:
        return '本次操作未能完成，数据没有变更，请稍后重试。';
      case TaskFailureCode.unavailable:
        return message.isEmpty ? BackendUnavailable.defaultMessage : message;
      case TaskFailureCode.network:
        return message.isEmpty ? '网络连接不可用或超时，请重试。' : message;
      case TaskFailureCode.unknown:
        return message.isEmpty ? '操作失败，请重试。' : message;
    }
  }

  @override
  String toString() =>
      'TaskFailure(${code.name}${partialSaved ? ', partialSaved' : ''}'
      '${writeConfirmed ? ', writeConfirmed' : ''}): $message';
}

/// 未接入真实后端的显式失败。
///
/// 默认（未注入 repository）实现只会抛出本异常：调用方必定看到失败，
/// **不会**把空结果或本地演示数据当成成功。真实适配等待服务端派生契约。
///
/// [defaultMessage] 是**面向用户**的文字：只说明当前无法读取或保存，
/// 不出现契约、生成客户端、端点、替身等实现细节。
class BackendUnavailable extends TaskFailure {
  /// 面向用户的失败说明（不泄露实现细节）。
  static const String defaultMessage = '任务服务暂不可用，暂时无法读取或保存任务，请稍后重试。';

  const BackendUnavailable([String message = defaultMessage])
    : super(TaskFailureCode.unavailable, message);
}

/// 把任意异常转成页面可用的一句文字。
///
/// 未识别的异常只给一句产品文字：不把异常类名、堆栈或内部细节渲染到界面上。
String describeTaskError(Object? error) {
  if (error == null) return '';
  if (error is TaskFailure) return error.displayMessage;
  return '操作失败，请稍后重试。';
}

/// 失败类别对应的页面标题，供 `AsyncRegion` 使用。
String taskErrorTitle(Object? error) {
  if (error is TaskFailure) {
    if (error.partialSaved) return '任务内容已保存';
    if (error.writeConfirmed) return '任务已保存';
    switch (error.code) {
      case TaskFailureCode.unavailable:
        return '任务数据暂不可用';
      case TaskFailureCode.forbidden:
        return '没有访问权限';
      case TaskFailureCode.unauthenticated:
        return '登录状态已失效';
      case TaskFailureCode.admissionDenied:
        return '管理端准入已失效';
      case TaskFailureCode.notFound:
        return '任务不存在';
      case TaskFailureCode.stateConflict:
        return '任务状态已变化';
      case TaskFailureCode.validation:
        return '内容需要修正';
      case TaskFailureCode.network:
        return '网络不可用';
      case TaskFailureCode.internalError:
        return '系统暂时不可用';
      case TaskFailureCode.unknown:
        return '读取失败';
    }
  }
  return '读取失败';
}
