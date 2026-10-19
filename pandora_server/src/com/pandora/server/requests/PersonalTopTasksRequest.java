package com.pandora.server.requests;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

/**
 * 整次替换本人个人十大任务名单。
 *
 * <p>提交的是<b>本人名单的完整目标状态</b>：未出现在 entries 里的任务，其展示顺序
 * 被清空（等价于取消展示，关联事实保留）。整次提交原子生效 —— 任一条目不满足
 * 关联、权限、顺序唯一或十条上限时整体失败，原名单保持不变。
 *
 * <p>{@code displayOrder} 显式给出而不是用数组下标：错误族里「展示顺序超出 1..10」
 * 与「顺序槽冲突」都需要一个可表达、可校验的顺序值。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 的「个人名单写入只改本人展示顺序」。
 */
public record PersonalTopTasksRequest(

        @NotNull(message = "名单条目不能缺失；清空名单请提交空数组")
        @Size(max = 10, message = "个人名单最多十条")
        List<@Valid @NotNull(message = "名单条目不能为空") Entry> entries
) {

    /**
     * 一条入选条目。
     *
     * @param taskId       任务标识；必须与本人存在有效关联
     * @param displayOrder 展示顺序，1..10，且本人名单内不重复
     */
    public record Entry(

            @NotNull(message = "任务标识不能为空")
            Long taskId,

            @NotNull(message = "展示顺序不能为空")
            Integer displayOrder
    ) {
    }
}
