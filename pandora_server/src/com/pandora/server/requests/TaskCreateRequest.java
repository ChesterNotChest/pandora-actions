package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 创建任务。
 *
 * <p>请求里<b>没有创建者</b>：创建者是当前操作者，只能由服务端从身份得出。
 * 让客户端自报创建者，等于把「谁是创建者」这一权限判定的根基交给调用方。
 *
 * <p>{@code assigneeUserIds} 是<b>可选</b>的关联人：给出时与任务创建同事务写入，
 * 任一用户不存在则整次创建失败，不留下「任务建了、关联没写」的半截结果；
 * 缺省或空数组表示创建时没有关联人。它不是创建者，也不参与审核资格判定。
 *
 * <p>跨字段校验（结束时间不早于开始时间）不在注解里做，那条规则需要同时看两个字段，
 * 由服务层判定并归入 {@code VALIDATION_FAILED}。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「任务具有起止时间」与
 * openspec/specs/backend--task-user/spec.md 的「关系写入不能绕过任务审核」。
 */
public record TaskCreateRequest(

        @NotBlank(message = "任务名称不能为空")
        @Size(max = 200, message = "任务名称不超过 200 字")
        String name,

        @Size(max = 20000, message = "任务详情过长")
        String detail,

        @NotNull(message = "开始时间不能为空")
        LocalDateTime startTime,

        @NotNull(message = "结束时间不能为空")
        LocalDateTime endTime,

        List<@NotNull(message = "关联人标识不能为空") Long> assigneeUserIds
) {
}
