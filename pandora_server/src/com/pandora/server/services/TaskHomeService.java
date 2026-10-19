package com.pandora.server.services;

import com.pandora.server.repositories.TaskHomeRepository;
import com.pandora.server.repositories.TaskHomeSlotRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskHomeView;
import com.pandora.server.requests.TaskHomeWrite;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskHome;
import com.pandora.server.schema.TaskHomeSlot;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;
import java.util.Arrays;
import com.pandora.server.schema.TaskStatus;
import org.springframework.data.domain.PageRequest;

/** 公司十大任务独立配置，不向 task 表添加配置字段。 */
@Service
public class TaskHomeService {
    private final TaskHomeRepository homes;
    private final TaskHomeSlotRepository slots;
    private final TaskRepository tasks;

    public TaskHomeService(TaskHomeRepository homes, TaskHomeSlotRepository slots,
                           TaskRepository tasks) {
        this.homes = homes;
        this.slots = slots;
        this.tasks = tasks;
    }

    @Transactional
    public TaskHomeView read(UserFact actor) {
        requireManager(actor);
        TaskHome home = requireHome();
        return view(home, actor.id(), false);
    }

    /** 配置候选是全公司任务；不得套用普通详情的层级范围。 */
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> candidates(UserFact actor, String keyword, int page, int size) {
        requireManager(actor);
        Paging.requireValid(page, size);
        String search = keyword == null || keyword.isBlank() ? null : keyword.trim();
        var found = tasks.findSummariesFiltered(Arrays.asList(TaskStatus.values()),
                TaskStatus.IN_PROGRESS, search, null, null, true,
                List.of(-1L), List.of(-1L), PageRequest.of(page, size));
        return PageResult.of(found.getContent().stream()
                .map(task -> TaskSummaryResponse.of(task, actor.id())).toList(),
                page, size, found.getTotalElements());
    }

    @Transactional
    public TaskHomeView displayed(UserFact actor) {
        TaskHome home = requireHome();
        return view(home, actor.id(), true);
    }

    @Transactional
    public TaskHomeView configure(UserFact actor, TaskHomeWrite request) {
        requireManager(actor);
        // 本服务也由内部用例调用；不能只依赖 HTTP 的 Bean Validation。
        if (request == null || request.revision() == null || request.revision() < 0) {
            throw ApiException.validation("revision", "配置版本必须为非负整数");
        }
        if (request.entries() == null || request.entries().size() > 10) {
            throw ApiException.validation("entries", "公司十大任务须提供列表且最多十条");
        }
        if (request.entries().stream().anyMatch(entry -> entry == null
                || entry.taskId() == null || entry.taskId() <= 0)) {
            throw ApiException.validation("entries", "任务标识必须为正整数");
        }
        if (request.entries().stream().map(TaskHomeWrite.Entry::taskId).distinct().count()
                != request.entries().size()) {
            throw ApiException.validation("entries", "公司十大任务不能重复");
        }
        TaskHome home = requireHome();
        if (home.getRevision() != request.revision()) {
            throw ApiException.stateConflict("公司十大任务配置已被其他人修改");
        }
        for (TaskHomeWrite.Entry entry : request.entries()) {
            requireTask(entry.taskId());
        }
        assign(slots.lockOrdered(), request.entries());
        home.advance();
        return view(home, actor.id(), false);
    }

    /** 删除任务时紧凑移除，不自动补入其它任务。调用方事务会覆盖两表。 */
    @Transactional
    public void remove(long taskId) {
        TaskHome home = requireHome();
        List<TaskHomeSlot> ordered = slots.lockOrdered();
        List<TaskHomeWrite.Entry> remaining = ordered.stream()
                .filter(slot -> !slot.isDisabled() && slot.getTaskId() != taskId)
                .map(slot -> new TaskHomeWrite.Entry(slot.getTaskId(), slot.isDisplayed()))
                .toList();
        if (remaining.size() != ordered.stream().filter(slot -> !slot.isDisabled()).count()) {
            assign(ordered, remaining);
            home.advance();
        }
    }

    /** 删除和配置写入均先锁配置根，再锁任务，防止失效任务重新入选。 */
    @Transactional
    public void lockForTaskDeletion() {
        requireHome();
    }

    private TaskHome requireHome() {
        TaskHome home = homes.lockRoot();
        if (home == null) throw new IllegalStateException("公司十大任务配置根缺失");
        return home;
    }

    private Task requireTask(long id) {
        return tasks.findByIdAndDisabledFalseForUpdate(id).orElseThrow(ApiException::taskNotFound);
    }

    private TaskHomeView view(TaskHome home, long viewerId, boolean displayedOnly) {
        List<TaskHomeView.Entry> entries = new ArrayList<>();
        int position = 0;
        for (TaskHomeSlot slot : slots.lockOrdered()) {
            if (slot.isDisabled() || (displayedOnly && !slot.isDisplayed())) continue;
            Task task = tasks.findByIdAndDisabledFalse(slot.getTaskId()).orElse(null);
            if (task == null) continue;
            entries.add(new TaskHomeView.Entry(position++, slot.isDisplayed(),
                    TaskSummaryResponse.of(task, viewerId)));
        }
        return new TaskHomeView(home.getRevision(), entries);
    }

    private static void assign(List<TaskHomeSlot> slots, List<TaskHomeWrite.Entry> entries) {
        if (slots.size() != 10) throw new IllegalStateException("公司十大任务配置槽位缺失");
        for (int i = 0; i < slots.size(); i++) {
            TaskHomeWrite.Entry entry = i < entries.size() ? entries.get(i) : null;
            slots.get(i).assign(entry == null ? null : entry.taskId(),
                    entry != null && entry.displayed());
        }
    }

    private static void requireManager(UserFact actor) {
        if (actor.role() != Role.ADMIN && actor.role() != Role.FOUNDER) {
            throw ApiException.forbidden();
        }
    }
}
