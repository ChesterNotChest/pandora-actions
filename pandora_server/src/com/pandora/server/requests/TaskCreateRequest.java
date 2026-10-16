package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDateTime;

/**
 * 创建任务。
 *
 * <p>请求里<b>没有创建者</b>：创建者是当前操作者，只能由服务端从身份得出。
 * 让客户端自报创建者，等于把「谁是创建者」这一权限判定的根基交给调用方。
 *
 * <p>请求里也<b>没有关联人</b>：任务—用户关系表属 {@code backend--task-user}，
 * 本变更未实现它。字段不存在而不是「接受后丢弃」—— 后者是把失败伪装成成功。
 *
 * <p>跨字段校验（结束时间不早于开始时间）不在注解里做，那条规则需要同时看两个字段，
 * 由服务层判定并归入 {@code VALIDATION_FAILED}。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「任务具有起止时间」。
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
        LocalDateTime endTime
) {
}
