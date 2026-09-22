package com.pandora.server.services;

import com.pandora.server.schema.AuthDtos;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDtos;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;
import java.util.Objects;

/**
 * 实体 → 接口数据形状的装配。
 *
 * <p>集中在一处，因为这些转换里含<b>判定</b>而不是纯粹的字段搬运 ——
 * 尤其是「来源」。把它写在两个控制器里，两地迟早会给出不同的答案。
 */
@Component
public class ViewAssembler {

    /**
     * 任务的「来源」—— <b>相对当前用户的判定，不是任务的固有属性</b>。
     *
     * <p>他人派发给当前用户的 → 「公司」；当前用户自己创建的 → 「个人」。
     *
     * <p>所以同一条由上级创建并派发的任务，对下级是「公司」，对上级本人是
     * 「个人」—— 这是需求方明确确认的预期行为，也正是它不能是存储列的理由：
     * 一列数据无法同时是这两个值。见 {@code design.md} D7。
     */
    public String sourceOf(Task task, Long currentUserId) {
        return Objects.equals(task.getCreatorId(), currentUserId) ? "个人" : "公司";
    }

    public TaskDtos.TaskView toTaskView(Task task,
                                        String creatorName,
                                        List<UserDtos.NamedRef> assignees,
                                        long entryCount,
                                        List<JournalDtos.JournalEntryView> entries,
                                        Long currentUserId) {
        return new TaskDtos.TaskView(
                task.getId(),
                task.getName(),
                task.getDetail(),
                task.getPriority().label(),
                task.getStatus().label(),
                sourceOf(task, currentUserId),
                task.getCreatorId(),
                creatorName,
                task.getStartTime(),
                task.getEndTime(),
                task.getFinishedAt(),
                assignees,
                entryCount,
                entries == null ? List.of() : entries);
    }

    public JournalDtos.JournalEntryView toEntryView(JournalEntry entry, String taskName) {
        return new JournalDtos.JournalEntryView(
                entry.getId(),
                entry.getTaskId(),
                taskName,
                entry.getContent(),
                entry.getCreatedAt());
    }

    public JournalDtos.JournalView toJournalView(Journal journal,
                                                 List<UserDtos.NamedRef> referencedTasks,
                                                 List<JournalDtos.JournalEntryView> entries) {
        return new JournalDtos.JournalView(
                journal.getId(),
                journal.getLogDate(),
                journal.getContentToday(),
                journal.getContentPlan(),
                referencedTasks,
                entries,
                journal.getUpdatedAt());
    }

    public UserDtos.UserSummary toUserSummary(User user,
                                             List<UserDtos.NamedRef> departments,
                                             List<UserDtos.NamedRef> teams) {
        return new UserDtos.UserSummary(
                user.getId(),
                user.getUsername(),
                user.getName(),
                user.getAge(),
                user.getPosition().label(),
                user.getJobTitle() == null ? null : user.getJobTitle().label(),
                user.getMbti(),
                user.getAvatarUrl(),
                user.getRecordStatus().label(),
                departments,
                teams);
    }

    public UserDtos.ProfileView toProfileView(User user,
                                              List<UserDtos.NamedRef> departments,
                                              List<UserDtos.NamedRef> teams) {
        return new UserDtos.ProfileView(
                user.getId(),
                user.getUsername(),
                user.getName(),
                user.getAge(),
                user.getPosition().label(),
                user.getJobTitle() == null ? null : user.getJobTitle().label(),
                user.getMbti(),
                user.getAvatarUrl(),
                departments,
                teams);
    }

    public AuthDtos.CurrentUser toCurrentUser(User user,
                                              List<UserDtos.NamedRef> departments,
                                              List<UserDtos.NamedRef> teams) {
        return new AuthDtos.CurrentUser(
                user.getId(),
                user.getUsername(),
                user.getName(),
                user.getPosition().label(),
                user.getJobTitle() == null ? null : user.getJobTitle().label(),
                user.getAge(),
                user.getMbti(),
                user.getAvatarUrl(),
                departments.stream().map(UserDtos.NamedRef::name).toList(),
                teams.stream().map(UserDtos.NamedRef::name).toList());
    }

    /** 从「id → 名称」映射里安全取名。查不到返回空串，不抛异常。 */
    public String nameOf(Map<Long, String> names, Long id) {
        return id == null ? "" : names.getOrDefault(id, "");
    }
}
