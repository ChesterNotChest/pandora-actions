package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.time.OffsetDateTime;
import java.util.List;

/**
 * 创建任务。
 *
 * <p>请求里<b>没有创建者</b>：创建者是当前操作者，只能由服务端从身份得出。
 * 让客户端自报创建者，等于把「谁是创建者」这一权限判定的根基交给调用方。
 *
 * <p>{@code assigneeUserIds} 是<b>必填</b>的关联人：创建任务必须至少有一个关联人，
 * 缺省或空数组按 400 {@code VALIDATION_FAILED} 拒绝；给出时与任务创建同事务写入，
 * 任一用户不存在则整次创建失败，不留下「任务建了、关联没写」的半截结果。
 * 它不是创建者，也不参与审核资格判定。
 *
 * <p>{@code initialTagIds} 是<b>可选</b>的初始标签：仅引用仍有效的标签，重复标识
 * 按首次出现保序去重；给出时与任务、关联人在同一事务内写标记关系，任一标签
 * 不存在或已停用则整次创建失败。缺省或空数组表示创建时没有标签，不先建任务
 * 再调用普通标记接口。
 *
 * <p>{@code customerIds} 是<b>可选</b>的客户关联：每个标识必须是正整数，按首次
 * 出现保序去重；给出时与任务、关联人和初始标签在同一事务内写入，任一客户不存在、
 * 已失去本人授权或任务已不可编辑都使整次创建失败。缺省或空数组表示不建立客户
 * 关系。创始人/管理员同样不能以客户管理范围替代本人有效 {@code customer_user}。
 *
 * <p>起止时间必须带 {@code Z} 或偏移，服务端归一为 UTC；不带偏移的本地时间
 * 不再被接受。名称与详情按 Java {@code String.length()}（UTF-16 代码单元）
 * 计量，上限分别为 200 与 20,000。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「任务具有起止时间」「创建任务可
 * 原子写入初始标签」「创建任务可原子写入客户关联」与
 * openspec/specs/backend--task-user/spec.md 的「关系写入不能绕过任务审核」。
 */
public record TaskCreateRequest(

        @NotBlank(message = "任务名称不能为空")
        @Size(max = 200, message = "任务名称不超过 200 个 UTF-16 代码单元")
        @Schema(maxLength = 200,
                description = "任务名称；最多 200 个 UTF-16 代码单元（Java String.length）")
        String name,

        @Size(max = 20000, message = "任务详情不超过 20000 个 UTF-16 代码单元")
        @Schema(maxLength = 20000,
                description = "任务详情；最多 20000 个 UTF-16 代码单元（Java String.length）")
        String detail,

        @NotNull(message = "开始时间不能为空")
        @Schema(type = "string", format = "date-time",
                description = "ISO-8601 时刻，必须带 Z 或偏移；服务端归一为 UTC 毫秒")
        OffsetDateTime startTime,

        @NotNull(message = "结束时间不能为空")
        @Schema(type = "string", format = "date-time",
                description = "ISO-8601 时刻，必须带 Z 或偏移；服务端归一为 UTC 毫秒")
        OffsetDateTime endTime,

        @NotNull(message = "请至少选择一个关联人")
        @Size(min = 1, message = "请至少选择一个关联人")
        @Schema(description = "创建任务时的关联人标识；必填且至少一个，"
                + "任一用户不存在时整次创建失败")
        List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds,

        @Schema(description = "任务所属部门。普通创建人省略时取本人当前有效部门，"
                + "提交不同部门或本人无部门时拒绝；创始人/管理员必须显式提交非空有效部门")
        Integer departmentId,

        @Schema(defaultValue = "false",
                description = "是否全天任务；true 时前端不展示时分，读取按业务日覆盖整天。缺省为 false")
        Boolean allDay,

        @Schema(description = "初始标签标识；仅创建时生效，缺省或空数组表示不选标签。"
                + "重复标识按首次出现保序去重，未知或已停用标签使整次创建失败")
        List<@NotNull(message = "初始标签标识不能为空")
             @Positive(message = "初始标签标识必须为正整数") Long> initialTagIds,

        @Schema(description = "可选客户标识；仅创建时生效，缺省或空数组表示不关联客户。"
                + "每项为正整数，按首次出现保序去重；任一客户不存在或已失去本人授权"
                + "使整次创建失败")
        List<@NotNull(message = "客户标识不能为空")
             @Positive(message = "客户标识必须为正整数") Long> customerIds
) {
    /** 兼容不带全天标记、初始标签与客户的既有调用。 */
    public TaskCreateRequest(String name, String detail, OffsetDateTime startTime,
                             OffsetDateTime endTime,
                             List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds) {
        this(name, detail, startTime, endTime, assigneeUserIds, null, null, null, null);
    }

    /** 兼容不带初始标签与客户的既有调用：缺省表示创建时没有标签和客户。 */
    public TaskCreateRequest(String name, String detail, OffsetDateTime startTime,
                             OffsetDateTime endTime,
                             List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds,
                             Boolean allDay) {
        this(name, detail, startTime, endTime, assigneeUserIds, null, allDay, null, null);
    }

    /** 带显式部门、但不带全天、初始标签与客户的创建请求。 */
    public TaskCreateRequest(String name, String detail, OffsetDateTime startTime,
                             OffsetDateTime endTime,
                             List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds,
                             Integer departmentId) {
        this(name, detail, startTime, endTime, assigneeUserIds, departmentId, null, null, null);
    }

    /** 全天标记；{@code null} 视为非全天。 */
    public boolean allDayOrDefault() {
        return Boolean.TRUE.equals(allDay);
    }
}
