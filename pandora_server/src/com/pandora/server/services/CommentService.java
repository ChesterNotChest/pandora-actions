package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;


import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;

@Service
public class CommentService {
    private final CommentRepository comments;
    private final TargetAccess targets;
    private final BusinessTime time;
    private final AdminAuditRecorder audit;
    private final NotificationOperations notifications;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public CommentService(CommentRepository comments, TargetAccess targets, BusinessTime time) {
        this(comments, targets, time, AdminAuditRecorder.NOOP);
    }

    public CommentService(CommentRepository comments, TargetAccess targets, BusinessTime time,
                          AdminAuditRecorder audit) {
        this(comments,targets,time,audit,null);
    }
    @Autowired
    public CommentService(CommentRepository comments, TargetAccess targets, BusinessTime time,
                          AdminAuditRecorder audit, NotificationOperations notifications) {
        this.notifications=notifications;
        this.comments = comments; this.targets = targets; this.time = time; this.audit = audit;
    }
    @Transactional(readOnly = true)
    public PageResult<CommentView> page(PermissionEvaluator.UserFact actor, TargetType type, long id, int page, int size) {
        pagination(page, size);
        targets.require(actor, type, id, false, false);
        long count = comments.count(type, id);
        long offset = (long) page * size;
        if (offset >= count || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, count, true);
        }
        List<Comment> rows = comments.page(type, id, Math.toIntExact(offset), size);
        Map<Long, String> names = comments.authorNames(rows.stream().map(Comment::getCreatorId).distinct().toList());
        return new PageResult<>(rows.stream().map(c -> view(c, names)).toList(), page, size,
                count, offset + size >= count);
    }
    @Transactional
    public CommentView create(PermissionEvaluator.UserFact actor, CommentWrite request) {
        AuditEvent failure = request == null
                ? AuditEvent.failure(actor.id(), AuditAction.COMMENT_CREATE,
                        AuditTargetType.COMMENT, null, null, null,
                        AuditSnapshot.empty())
                : AuditEvent.failure(actor.id(), AuditAction.COMMENT_CREATE,
                        AuditTargetType.COMMENT, null,
                        relatedType(request.targetType()), request.targetId(), AuditSnapshot.empty());
        try {
            String body = request.comment() == null ? "" : request.comment().strip();
            if (body.isBlank() || body.length() > 1000000) throw BusinessException.invalid("comment", "评论须为 1 至 1000000 字符");
            targets.require(actor, request.targetType(), request.targetId(), false, true);
            Comment comment = comments.save(new Comment(body, request.targetType(), request.targetId(), actor.id(), time.now()));
            if (notifications != null) notifications.commentCreated(comment);
            audit.record(actor.id(), AuditAction.COMMENT_CREATE,
                    AuditTargetType.COMMENT, comment.getId(),
                    relatedType(request.targetType()), request.targetId(),
                    AuditSnapshot.empty(), AuditSnapshots.comment(comment));
            return view(comment, comments.authorNames(List.of(actor.id())));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    private static AuditRelatedType relatedType(TargetType type) {
        return switch (type) {
            case TASK -> AuditRelatedType.TASK;
            case JOURNAL -> AuditRelatedType.JOURNAL;
            case CUSTOMER_LIAISON -> throw BusinessException.invalid("targetType", "目标类型不支持");
        };
    }
    private static CommentView view(Comment c, Map<Long, String> names) {
        return new CommentView(c.getId(), c.getComment(), c.getCreatorId(),
                names.getOrDefault(c.getCreatorId(), "用户"), c.getCreatedAt());
    }
    public static void pagination(int page, int size) {
        if (page < 0 || size < 1 || size > 100) throw BusinessException.invalid("page", "页码须非负，每页数量须为 1 至 100");
    }
}
