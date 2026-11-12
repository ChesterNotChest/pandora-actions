package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import java.util.List;

public final class TaskHistoryDtos {
    private TaskHistoryDtos() {}
    public record TaskHistoryPerson(long id, String name) {}
    public record TaskHistoryTag(long id, String name, String color) {}
    public record TaskHistorySnapshot(String name, String detail, String startTime, String endTime,
            boolean allDay, String status, String completedTime, long creatorId, String creatorName,
            String createdTime, boolean disabled, List<TaskHistoryPerson> assignees, List<TaskHistoryTag> tags) {}
    public record TaskHistoryTask(long id, String name, String status, boolean disabled,
            long versionCount, String lastChangedAt, String lastChangedBy) {}
    public record TaskHistoryVersion(long id, long taskId, long version, String recordedAt,
            long actorId, String actorName, String action, Long sourceVersionId, String summary) {}
    public record TaskHistoryDetail(TaskHistoryVersion version, TaskHistorySnapshot snapshot,
            String currentToken, long latestVersionId, boolean canRestore) {}
    public record TaskHistoryRestoreRequest(@NotNull @Positive Long versionId,
            @NotBlank @Pattern(regexp = "[a-f0-9]{64}") String expectedToken,
            boolean restoreAssignees, boolean restoreTags) {}
}
