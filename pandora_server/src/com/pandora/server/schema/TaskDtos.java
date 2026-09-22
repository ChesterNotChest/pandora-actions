package com.pandora.server.schema;

import com.pandora.server.schema.UserDtos.NamedRef;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 任务相关的数据形状。
 */
public final class TaskDtos {

    private TaskDtos() {
    }

    /**
     * 一个任务的呈现。
     *
     * @param source     来源。<b>算出</b>的，不是存储的 —— 创建者是当前用户即
     *                   「个人」，否则「公司」。同一条上级派发的任务，
     *                   对下级是公司、对上级本人是个人
     * @param entryCount 进度：挂在该任务下的日志条条数。任务自身没有进度字段
     * @param entries    日志条。只有展开时才带，列表接口里为空
     */
    public record TaskView(
            Long id,
            String name,
            String detail,
            String priority,
            String status,
            String source,
            Long creatorId,
            String creatorName,
            LocalDateTime startTime,
            LocalDateTime endTime,
            LocalDateTime finishedAt,
            List<NamedRef> assignees,
            long entryCount,
            List<JournalDtos.JournalEntryView> entries) {
    }

    /**
     * 新建任务。公司成员均可创建，不因职位高低被排除。
     *
     * @param assigneeIds 关联人。上级向下级派发即在此填下级 —— 派发<b>无需</b>
     *                    对方确认，任务直接归属该下级
     */
    public record CreateTaskRequest(
            @NotBlank(message = "任务名称不能为空") String name,
            String detail,
            @NotNull(message = "优先级不能为空") String priority,
            LocalDateTime startTime,
            LocalDateTime endTime,
            List<Long> assigneeIds) {
    }

    /** 修改任务。{@code null} 表示不改动。 */
    public record UpdateTaskRequest(
            String name,
            String detail,
            String priority,
            LocalDateTime startTime,
            LocalDateTime endTime,
            List<Long> assigneeIds) {
    }

    /**
     * 主页的四个板块。
     *
     * <p>两个维度：「谁派的」与「优先级」。这是唯一一套分类 ——
     * 原始草图上的「重要 × 紧急」与「日志展示」都不作数。
     *
     * @param dispatchedHigh 他人派发给当前用户的高优先级任务
     * @param dispatchedLow  他人派发给当前用户的低优先级任务
     * @param createdHigh    当前用户自己创建的高优先级任务
     * @param createdLow     当前用户自己创建的低优先级任务
     */
    public record HomePanels(
            List<TaskView> dispatchedHigh,
            List<TaskView> dispatchedLow,
            List<TaskView> createdHigh,
            List<TaskView> createdLow) {
    }

    /**
     * 视图（日历）的一天。
     *
     * @param date  该日
     * @param tasks 落在该日的任务
     */
    public record CalendarDay(String date, List<TaskView> tasks) {
    }

    /** 视图某个月的呈现。月视图按天给出，日视图即取其中一天。 */
    public record CalendarMonth(int year, int month, List<CalendarDay> days) {
    }

    /** 管理端首页的统计。指标口径与规格措辞一致：「已关闭」而非「已完成」。 */
    public record AdminStats(
            long taskTotal,
            long taskInProgress,
            long taskClosed,
            long userActive,
            long departmentCount,
            long teamCount) {
    }
}
