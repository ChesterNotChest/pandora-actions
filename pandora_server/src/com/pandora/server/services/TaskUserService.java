package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;


import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.requests.PersonalTopTaskResponse;
import com.pandora.server.requests.PersonalTopTasksRequest;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TaskUserService {
    public static final int PERSONAL_TOP_LIMIT = 10;
    public static final int UPCOMING_HOME_LIMIT = 10;
    public record AssigneeReplacement(List<Long> assigneeIds, boolean changed, int beforeCount) {}
    private final TaskUserOperations operations;
    public TaskUserService(TaskUserOperations operations) { this.operations = operations; }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public AssigneeReplacement replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        return operations.replaceAssignees(actorId,taskId,userIds);
    }
    public void lockAssignees(List<Long> userIds) {
        operations.lockAssignees(userIds);
    }
    @Transactional
    public void assignForNewTask(long taskId, List<Long> userIds) {
        operations.assignForNewTask(taskId,userIds);
    }
    public void requireUsersExist(List<Long> userIds) {
        operations.requireUsersExist(userIds);
    }
    @Transactional(readOnly = true)
    public List<Long> listAssigneeIds(long actorId, long taskId) {
        return operations.listAssigneeIds(actorId,taskId);
    }
    @Transactional(readOnly = true)
    public List<Long> listAssigneeIds(long taskId) {
        return operations.listAssigneeIds(taskId);
    }
    @Transactional(readOnly = true)
    public List<Long> relatedTaskIdsOfUser(long userId) {
        return operations.relatedTaskIdsOfUser(userId);
    }
    @Transactional(readOnly = true)
    public List<TaskSummaryResponse> homeTopTen(long actorId) {
        return operations.homeTopTen(actorId);
    }
    @Transactional(readOnly = true)
    public List<TaskSummaryResponse> upcomingHome(long actorId) {
        return operations.upcomingHome(actorId);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> candidateTasks(long actorId, int page, int size) {
        return operations.candidateTasks(actorId,page,size);
    }
    @Transactional(readOnly = true)
    public List<PersonalTopTaskResponse> personalTop(long actorId) {
        return operations.personalTop(actorId);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public List<PersonalTopTaskResponse> replacePersonalTop(
            long actorId, List<PersonalTopTasksRequest.Entry> entries) {
        return operations.replacePersonalTop(actorId,entries);
    }
}
