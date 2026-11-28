package com.pandora.server.services.shared;

import com.pandora.server.services.*;

import java.io.Serial;
import java.util.Map;

/**
 * 可预期的业务失败。
 *
 * <p>服务层用它表达失败，<b>不表达 HTTP</b>：{@link ErrorCode} 由控制层的统一异常处理
 * 映射为状态码与响应体。这样业务层不依赖 Web 层类型，也保证同一类失败在所有接口
 * 得到同一个 code。
 *
 * <p>工厂方法刻意收窄了调用方能说的话：
 * <ul>
 *   <li>{@link #forbidden()} <b>不接受文案</b> —— 无权限的 message 必须统一，
 *       一旦允许调用方定制，就会有人把任务名称或归属写进去，从而把无权对象枚举出来。
 *       把这条做成「无法表达」而不是「约定不要」，才守得住。</li>
 *   <li>{@link #notFound()} 同样不带参数 —— 不存在语义不携带内部标识或查询细节。</li>
 * </ul>
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md 与
 * openspec/specs/backend--role-permission/spec.md 的「权限不足的拒绝不通过错误细节
 * 枚举无权对象」。
 */
public class ApiException extends RuntimeException {

    @Serial
    private static final long serialVersionUID = 1L;

    private final ErrorCode code;
    private final Map<String, String> fields;

    private ApiException(ErrorCode code, String message, Map<String, String> fields) {
        super(message);
        this.code = code;
        this.fields = Map.copyOf(fields);
    }

    /** 参数校验失败，并指明失败字段。 */
    public static ApiException validation(String message, Map<String, String> fields) {
        return new ApiException(ErrorCode.VALIDATION_FAILED, message, fields);
    }

    /** 单个字段的校验失败。 */
    public static ApiException validation(String field, String fieldMessage) {
        return validation("请求参数校验失败", Map.of(field, fieldMessage));
    }

    /** 请求的任务不存在。文案固定，不回显标识。 */
    public static ApiException taskNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "请求的任务不存在", Map.of());
    }

    /** 请求的用户不存在。文案固定，不回显标识。 */
    public static ApiException userNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "请求的用户不存在", Map.of());
    }

    /** 请求的每日事项不存在或已逻辑删除。文案固定，不回显标识。 */
    public static ApiException dailyItemNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "请求的每日事项不存在", Map.of());
    }

    /** 请求的团队不存在。文案固定，不回显标识。 */
    public static ApiException teamNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "请求的团队不存在", Map.of());
    }

    /** 请求的用户—团队关系不存在。文案固定，不回显标识。 */
    public static ApiException userTeamRelationNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "请求的用户团队关系不存在", Map.of());
    }

    /**
     * 选中的任务与本人已无有效关联。
     *
     * <p>与 {@link #forbidden()} 区分：这里是「关系没了」，不是「你看不了」。
     * 文案同样固定，不回显任务标识或归属。
     */
    public static ApiException assignmentNotFound() {
        return new ApiException(ErrorCode.NOT_FOUND, "选中的任务没有有效关联", Map.of());
    }

    /**
     * 已认证但无权限。
     *
     * <p>文案固定且不接受参数：调用方无法借它透露目标对象的存在性、名称或归属。
     */
    public static ApiException forbidden() {
        return new ApiException(ErrorCode.FORBIDDEN, "没有执行该操作的权限", Map.of());
    }

    /** 状态冲突。文案由调用方给出，说明是哪一条状态前提不成立。 */
    public static ApiException stateConflict(String message) {
        return new ApiException(ErrorCode.STATE_CONFLICT, message, Map.of());
    }

    /** 未认证：请求未标识操作者。合同见 {@code backend--user}。 */
    public static ApiException unauthenticated() {
        return new ApiException(ErrorCode.UNAUTHENTICATED, "未认证或凭据无效", Map.of());
    }

    public ErrorCode getCode() {
        return code;
    }

    /** 字段级校验错误；无字段错误时为空 Map，不为 null。 */
    public Map<String, String> getFields() {
        return fields;
    }
}
