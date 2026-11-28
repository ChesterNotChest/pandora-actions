package com.pandora.server.services.TagTargetModule;

import com.pandora.server.services.*;

import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.TargetType;
import org.springframework.stereotype.Component;
import java.util.*;

/** 只装配已经通过目标权限过滤的响应，整页一次查询，不逐任务查标签。 */
@Component
public class TagProjection {
    private final TagTargetRepository repository;
    public TagProjection(TagTargetRepository repository) { this.repository = repository; }
    public List<TaskSummaryResponse> summaries(List<TaskSummaryResponse> rows) {
        var tags = repository.forTargets(TargetType.TASK, rows.stream().map(TaskSummaryResponse::id).toList());
        return rows.stream().map(r -> new TaskSummaryResponse(r.id(), r.name(), r.status(), r.creatorId(),
                r.startTime(), r.endTime(), r.createdTime(), tags.getOrDefault(r.id(), List.of()), r.pinned(),
                r.departmentId(), r.responsibleUserId())).toList();
    }
    public List<PersonalTopTaskResponse> personal(List<PersonalTopTaskResponse> rows) {
        var enriched = summaries(rows.stream().map(PersonalTopTaskResponse::task).toList());
        List<PersonalTopTaskResponse> result = new ArrayList<>();
        for (int i = 0; i < rows.size(); i++) result.add(new PersonalTopTaskResponse(rows.get(i).displayOrder(), enriched.get(i)));
        return List.copyOf(result);
    }
    public TaskDetailResponse detail(TaskDetailResponse r) {
        var tags = repository.forTargets(TargetType.TASK, List.of(r.id())).getOrDefault(r.id(), List.of());
        return new TaskDetailResponse(r.id(), r.name(), r.detail(), r.status(), r.creatorId(),
                r.departmentId(), r.responsibleUserId(),
                r.startTime(), r.endTime(), r.completedTime(), r.createdTime(), r.assigneeIds(), tags,
                r.allDay(), r.reviewEligible(), r.handoverRequest());
    }
    public List<JournalView> journals(List<JournalView> rows) {
        var tags = repository.forTargets(TargetType.JOURNAL, rows.stream().map(JournalView::id).toList());
        return rows.stream().map(r -> new JournalView(r.id(), r.content(), r.creatorId(), r.date(),
                tags.getOrDefault(r.id(), List.of()), r.createdAt())).toList();
    }
}
