package com.pandora.server.requests;


import com.pandora.server.services.UserModule.EmploymentDuration;
import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import com.pandora.server.controller.UserRequestJsonStrictness;

/**
 * 用户模块的请求与响应形状。
 *
 * <p>形状与实体分开：实体字段增删不直接改接口契约，接口要什么由这里的
 * 记录一对一表达。
 *
 * <p><b>任何形状里都没有口令</b> —— 不含明文、不含散列。唯一的例外是
 * 建立人员与管理员重置完成时的「一次性交付」，它是独立动作
 * （{@link InitialPasswordDelivered}），不是资料读取形状的一部分。
 *
 * <p><b>姓名与身份证号只出现在管理端形状里</b>：本人自助修改的
 * {@link SelfUpdateRequest} 不含这两个字段，因此「仅管理员可改」是
 * 契约层面的约束，不依赖前端隐藏。
 *
 * <p><b>未知字段严格性只作用于本文件的三个写入形状</b>
 * （{@link CreateRequest}、{@link UpdateRequest}、{@link SelfUpdateRequest}），
 * 由 {@code UserRequestJsonStrictness} 的按类型反序列化检查提供。
 * 这不是全局 Jackson 配置：其他模块的请求 DTO 仍保留原有的未知字段兼容行为，
 * 不因用户资料合同而收紧。
 */
public final class UserDtos {

    private UserDtos() {
        // 形状容器，不实例化。
    }

    /** Optional table filters; the service validates all values before querying. */
    public record TableQuery(String realName, String username, String phone,
                             List<String> positions, List<String> statuses,
                             String sortBy, String sortDirection,
                             Integer departmentId, Integer teamId, boolean pool) { }

    /**
     * 录入人员。
     *
     * <p><b>不接收口令</b>：初始密码由系统生成，请求里携带的任何密码值
     * 一律不采用 —— 与其收下再丢弃，不如根本不收。
     *
     * @param username 登录名，唯一
     * @param realName 姓名
     * @param idCard   身份证号，必填；18 位，出生日期有效且校验位正确
     * @param email    邮箱，可空
     * @param phone    手机号，可空；trim 后为空表示未填写，否则须为 11 位中国大陆号码
     * @param mbti     MBTI 类型，十六型之一，可空
     */
    public record CreateRequest(
            String username,
            @Schema(maxLength = 32, requiredMode = Schema.RequiredMode.REQUIRED,
                    pattern = "^[\\u3400-\\u4DBF\\u4E00-\\u9FFF\\uF900-\\uFAFF·]+$",
                    description = "姓名，必填；trim 后最多 32 个 Unicode 字符，只允许汉字与间隔号·")
            String realName,
            @Schema(maxLength = 18, requiredMode = Schema.RequiredMode.REQUIRED,
                    pattern = "^[0-9]{17}[0-9X]$",
                    description = "身份证号，必填；18 位，末位可为 X，出生日期有效且校验位正确")
            String idCard,
            @Schema(maxLength = 128, description = "邮箱，可空；须为单个 @ 的地址形状")
            String email,
            @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$",
                    description = "手机号，可空；trim 后为空表示未填写，否则须为 11 位中国大陆号码")
            String phone,
            @Schema(maxLength = 4, description = "MBTI 十六型之一，可空")
            String mbti
    ) {
        /** 旧测试/生成客户端的 Java 构造兼容；职位参数不再进入请求模型。 */
        @Deprecated
        public CreateRequest(String username, String realName, String idCard, String email,
                             String ignoredPosition, String phone, String mbti) {
            this(username, realName, idCard, email, phone, mbti);
        }

    }

    /**
     * 管理员变更人员资料。
     *
     * <p>不含登录名（登录名是身份，不改）、不含口令（口令走重置，见
     * 「管理员以独立授权重置他人密码」）、不含归属（归属由关系模块负责）。
     *
     * @param realName 姓名
     * @param idCard   身份证号；缺省/null 保持，提供时必须合法，不能空白清除
     * @param email    邮箱；空串/空白清除，缺省/null 保持
     * @param phone    手机号；空串/空白清除，缺省/null 保持，否则须为 11 位中国大陆号码
     * @param mbti     MBTI 类型，十六型之一；空串/空白清除，缺省/null 保持
     */
    public record UpdateRequest(
            @Schema(maxLength = 32,
                    pattern = "^[\\u3400-\\u4DBF\\u4E00-\\u9FFF\\uF900-\\uFAFF·]+$",
                    description = "姓名；缺省或 null 保留原值，提供时 trim 后最多 32 个 Unicode 字符，只允许汉字与间隔号·")
            String realName,
            @Schema(maxLength = 18, pattern = "^[0-9]{17}[0-9X]$",
                    description = "身份证号；缺省或 null 保留原值，提供时必须为合法 18 位号码，不能空白清除；生日随证件同步")
            String idCard,
            @Schema(maxLength = 128, description = "邮箱；空串或纯空白清除，缺省或 null 保留原值")
            String email,
            @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$",
                    description = "手机号；空串或纯空白清除，缺省或 null 保留原值")
            String phone,
            @Schema(maxLength = 4, description = "MBTI 十六型之一；空串或纯空白清除，缺省或 null 保留原值")
            String mbti
    ) {
        /** 旧测试/生成客户端的 Java 构造兼容；职位参数不再进入请求模型。 */
        @Deprecated
        public UpdateRequest(String realName, String idCard, String email,
                             String ignoredPosition, String phone, String mbti) {
            this(realName, idCard, email, phone, mbti);
        }

    }

    /**
     * 本人变更自己的资料。
     *
     * <p>本人能改的比管理员少几档：<b>职位、姓名、身份证号与生日都不在
     * 其中</b>。前三者的理由是身份与权限类信息只有管理员能改；生日自本轮
     * 起同样退出本人可写形状 —— 携带该字段的请求按未知字段整单拒绝，不改变
     * 既有生日。
     *
     * @param email 邮箱；空串/空白清除，缺省/null 保持
     * @param phone 手机号；空串/空白清除，缺省/null 保持，否则须为 11 位中国大陆号码
     * @param mbti  MBTI 类型，十六型之一；空串/空白清除，缺省/null 保持
     */
    public record SelfUpdateRequest(
            @Schema(maxLength = 128, description = "邮箱；空串或纯空白清除，缺省或 null 保留原值")
            String email,
            @Schema(maxLength = 11, pattern = "^1[3-9][0-9]{9}$",
                    description = "手机号；空串或纯空白清除，缺省或 null 保留原值")
            String phone,
            @Schema(maxLength = 4, description = "MBTI 十六型之一；空串或纯空白清除，缺省或 null 保留原值")
            String mbti
    ) {
    }

    /**
     * 人员列表的摘要。
     *
     * <p>字段按人员管理场景挑：识别一个人、并在列表里选中他需要什么。
     * 因此有登录名、姓名、职位、在岗状态与电话；不含时间戳与归属明细，
     * 也不含身份证号这类敏感身份信息（只在详情里出现）。
     *
     * @param userId   用户 id，与详情一致
     * @param username 登录名
     * @param realName 姓名
     * @param phone     电话号码
     * @param mbti      MBTI
     * @param status    在岗状态（ENABLED / DISABLED）
     * @param avatarUrl 服务端生成的头像读取入口；未设置时为 null，不暴露存储路径
     */
    public record Summary(
            Long userId,
            String username,
            String realName,
            String position,
            String phone,
            String mbti,
            String status,
            String avatarUrl,
            Integer departmentId,
            Integer teamId
    ) {
    }

    /**
     * 人员详情。
     *
     * <p>比摘要多的是这一场景需要的说明性内容：身份与联系字段（身份证号、
     * 邮箱、生日），记录何时建立、何时最后变更。仍不含口令。
     *
     * @param userId    用户 id，与列表一致
     * @param username  登录名
     * @param realName  姓名
     * @param idCard    身份证号；未登记时为空（历史数据原样返回，不伪造）
     * @param email     邮箱；未登记时为空
     * @param birthday  生日，只读；新写入由身份证号推导，历史数据原样返回
     * @param phone     电话号码
     * @param mbti      MBTI
     * @param status    在岗状态
     * @param department 有效单值部门归属；无归属时为 null
     * @param team       有效单值团队归属；无归属时为 null
     * @param avatarUrl 服务端生成的头像读取入口；未设置时为 null，不暴露存储路径
     * @param createdAt 建立时间
     * @param updatedAt 最后变更时间
     * @param employmentDays 在职天数派生字段：创建时刻的业务日历日到读取当日
     *                       的自然日差（东八区），同日为 0；实时计算，不落库
     */
    public record Detail(
            Long userId,
            String username,
            String realName,
            String idCard,
            String email,
            LocalDate birthday,
            String position,
            String phone,
            String mbti,
            String status,
            DepartmentSummary department,
            TeamSummary team,
            String avatarUrl,
            Instant createdAt,
            Instant updatedAt,
            long employmentDays,
            String employmentDuration
    ) {

    }

    /**
     * 本人头像上传成功后的受控读取入口。
     *
     * @param avatarUrl 带有服务端版本参数的头像读取入口
     */
    public record AvatarUpload(String avatarUrl) {
    }

    /**
     * 新口令的一次性交付。
     *
     * <p>只在建立人员与管理员重置完成时出现一次。交付后不再可读出，
     * 也不写入日志与指标；列表与详情里永远没有它。
     *
     * @param userId          用户 id
     * @param username        登录名，便于建立者交付
     * @param initialPassword 系统刚生成的口令
     */
    public record InitialPasswordDelivered(
            Long userId,
            String username,
            String initialPassword
    ) {

        /**
         * 一次性口令不得经默认 record {@code toString()} 进入 DEBUG 响应日志。
         * JSON 交付仍使用 record 组件名，不受此覆写影响。
         */
        @Override
        public String toString() {
            return "InitialPasswordDelivered(userId=" + userId
                    + ", username=" + username
                    + ", initialPassword=<redacted>)";
        }
    }

    /**
     * 在岗人数。
     *
     * @param activeCount 当前在岗且可查看的人员数，已排除 DISABLED
     */
    public record ActiveCount(long activeCount) {
    }
}
