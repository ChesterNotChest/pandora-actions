package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.services.TaskHistoryModule.TaskHistoryOperations;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.pandora.server.requests.TaskHistoryDtos;

@Service
public class TaskHistoryService {
    private final TaskHistoryOperations operations;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    public TaskHistoryService(TaskHistoryOperations operations) { this.operations = operations; }
    @Transactional(readOnly=true)
    public PageResult<TaskHistoryTask> tasks(UserFact actor,String keyword,int page,int size) {
        return operations.tasks(actor,keyword,page,size);
    }
    @Transactional(readOnly=true)
    public PageResult<TaskHistoryVersion> versions(UserFact actor,long taskId,int page,int size) {
        return operations.versions(actor,taskId,page,size);
    }
    @Transactional(readOnly=true)
    public TaskHistoryDetail detail(UserFact actor,long taskId,long versionId) {
        return operations.detail(actor,taskId,versionId);
    }
    @Transactional(readOnly=true)
    public PageResult<TaskHistoryTask> archivedTasks(UserFact actor,String keyword,int page,int size) {
        return operations.archivedTasks(actor,keyword,page,size);
    }
    @Transactional(readOnly=true)
    public PageResult<TaskHistoryVersion> archivedVersions(UserFact actor,long taskId,int page,int size) {
        return operations.archivedVersions(actor,taskId,page,size);
    }
    @Transactional(readOnly=true)
    public TaskHistoryDetail archivedDetail(UserFact actor,long taskId,long versionId) {
        return operations.archivedDetail(actor,taskId,versionId);
    }
    @Transactional(isolation=org.springframework.transaction.annotation.Isolation.READ_COMMITTED)
    public TaskHistoryDetail restore(UserFact actor,long taskId,TaskHistoryRestoreRequest request) {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
        return operations.restore(actor,taskId,request);
    }
}
