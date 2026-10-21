package com.pandora.server.requests;

import jakarta.validation.constraints.NotNull;

import java.util.List;

/**
 * 整组替换任务的关联人。
 *
 * <p>提交的是<b>目标集合</b>，不是增量：列表里没有的用户，其与任务的关联会被置失效；
 * 空数组表示清空全部关联。重复提交同一用户按一条处理（重复关联幂等成功）。
 *
 * <p>关联人只核验用户存在与操作者对任务的增改权限，不因关联发生在审核之前/之后
 * 而改变任务状态。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md。
 */
public record TaskAssigneesRequest(

        @NotNull(message = "关联人列表不能缺失；清空关联请提交空数组")
        List<@NotNull(message = "关联人标识不能为空") Long> userIds
) {
}
