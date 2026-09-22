package com.pandora.server.schema;

import com.pandora.server.schema.UserDtos.NamedRef;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 日志与日志条的数据形状。
 */
public final class JournalDtos {

    private JournalDtos() {
    }

    /**
     * 日志条 —— 日志被拆解出的原子构成，必挂在某项任务下。
     *
     * @param taskId   所属任务。<b>不可为空</b> —— 不存在不关联任务的日志条
     * @param taskName 所属任务名，供展示免去二次查询
     */
    public record JournalEntryView(
            Long id,
            Long taskId,
            String taskName,
            String content,
            LocalDateTime createdAt) {
    }

    /**
     * 一条日志。
     *
     * @param contentToday 当天的工作
     * @param contentPlan  未来的计划
     * @param referencedTasks 日志中引用（@）的任务。它们既作为拆解的上下文，
     *                        也用于「把任务快速加入当天日志」
     * @param entries      由本条日志拆解出的日志条
     */
    public record JournalView(
            Long id,
            LocalDate logDate,
            String contentToday,
            String contentPlan,
            List<NamedRef> referencedTasks,
            List<JournalEntryView> entries,
            LocalDateTime updatedAt) {
    }

    /**
     * 保存日志。新建与编辑共用 —— 每人每天一条，故服务端按「人 + 日期」
     * 决定是插入还是更新，客户端不需要区分。
     *
     * @param taskIds 本条日志关联的任务。用户通过引用把它们加入当天日志
     */
    public record SaveJournalRequest(
            @NotNull(message = "日期不能为空") LocalDate logDate,
            String contentToday,
            String contentPlan,
            List<Long> taskIds) {
    }

    /** 日志的历史列表项。 */
    public record JournalSummary(
            Long id,
            LocalDate logDate,
            String excerpt,
            long entryCount) {
    }
}
