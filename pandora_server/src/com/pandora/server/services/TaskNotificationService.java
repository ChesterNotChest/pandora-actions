package com.pandora.server.services;

import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.*;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.*;
import com.pandora.server.requests.NotificationDtos.*;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import java.util.*;

@Service
public class TaskNotificationService {
    private final NotificationOperations operations;

    public TaskNotificationService(NotificationOperations operations) {
        this.operations = operations;
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public Notification publishTaskEvent(Task task,NotificationEventType type,long actor,Long request) {
        return operations.publishTaskEvent(task, type, actor, request);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public void commentCreated(Comment comment) {
        operations.commentCreated(comment);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public void assigned(long taskId,long actor,Collection<Long> added) {
        operations.assigned(taskId, actor, added);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public Notification approveImmediately(long taskId,long actor) {
        return operations.approveImmediately(taskId, actor);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public Notification completeImmediately(long taskId, long actor) {
        return operations.completeImmediately(taskId, actor);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public void request(long taskId,long actor,boolean closing) {
        operations.request(taskId, actor, closing);
    }

    public void requireCurrentRequest(Task task,Long requestId) {
        operations.requireCurrentRequest(task, requestId);
    }

    @Transactional(propagation=Propagation.MANDATORY)
    public void resolve(long taskId,long actor,boolean closing,ReviewDecision decision) {
        operations.resolve(taskId, actor, closing, decision);
    }

    @Transactional(readOnly=true)
    public PageResult<Summary> page(long user,int page,int size) {
        return operations.page(user, page, size);
    }

    @Transactional(readOnly=true)
    public PageResult<Summary> page(long user,int page,int size,InboxFilter filter,EventCategory category) {
        return operations.page(user, page, size, filter, category);
    }

    @Transactional(readOnly=true)
    public Detail detail(long user,long id) {
        return operations.detail(user, id);
    }

    @Transactional(readOnly=true)
    public Unread unread(long user) {
        return operations.unread(user);
    }

    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Read read(long user,long id) {
        return operations.read(user, id);
    }

    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Read markUnread(long user,long id) {
        return operations.markUnread(user, id);
    }

    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Unread delete(long user,long id) {
        return operations.delete(user, id);
    }
}
