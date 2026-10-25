package com.pandora.server.services;

import com.pandora.server.repositories.CommentRepository;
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

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public CommentService(CommentRepository comments, TargetAccess targets, BusinessTime time) {
        this(comments, targets, time, AdminAuditRecorder.NOOP);
    }

    @Autowired
    public CommentService(CommentRepository comments, TargetAccess targets, BusinessTime time,
                          AdminAuditRecorder audit) {
        this.comments = comments; this.targets = targets; this.time = time; this.audit = audit;
    }
    @Transactional(readOnly = true)
    public PageResult<CommentView> page(PermissionEvaluator.UserFact actor, TargetType type, long id, int page, int size) {
        pagination(page, size);
        targets.require(actor, type, id, false, false);
        long count = comments.count(type, id);
        long offset = (long) page * size;
        List<Comment> rows = offset >= count ? List.of() : comments.page(type, id, Math.toIntExact(offset), size);
        Map<Long, String> names = comments.authorNames(rows.stream().map(Comment::getCreatorId).distinct().toList());
        return new PageResult<>(rows.stream().map(c -> view(c, actor.id(), names)).toList(), page, size,
                count, offset + size >= count);
    }
    @Transactional
    public CommentView create(PermissionEvaluator.UserFact actor, CommentWrite request) {
        AuditEvent failure = request == null || request.targetId() == null
                ? AuditEvent.failure(actor.id(), AuditAction.COMMENT_CREATE,
                        AuditTargetType.COMMENT, null, null, null,
                        AuditDetails.of("contentSummary",
                                request == null ? null : request.comment()))
                : AuditEvent.failure(actor.id(), AuditAction.COMMENT_CREATE,
                        AuditTargetType.COMMENT, null,
                        relatedType(request.targetType()), request.targetId(),
                        AuditDetails.of("contentSummary", request.comment()));
        try {
            String body = request.comment() == null ? "" : request.comment().strip();
            if (body.isBlank() || body.length() > 1000000) throw BusinessException.invalid("comment", "评论须为 1 至 1000000 字符");
            targets.require(actor, request.targetType(), request.targetId(), false, true);
            Comment comment = comments.save(new Comment(body, request.targetType(), request.targetId(), actor.id(), time.now()));
            audit.record(actor.id(), AuditAction.COMMENT_CREATE,
                    AuditTargetType.COMMENT, comment.getId(),
                    relatedType(request.targetType()), request.targetId(),
                    AuditDetails.of("contentSummary", body));
            return view(comment, actor.id(), comments.authorNames(List.of(actor.id())));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    @Transactional
    public void delete(PermissionEvaluator.UserFact actor, long id) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.COMMENT_DELETE,
                AuditTargetType.COMMENT, id, null, null,
                AuditDetails.of("commentId", id));
        try {
            Comment initial = comments.find(id).orElseThrow(BusinessException::notFound);
            // 所有写操作均先目标再评论，避免与目标生命周期产生相反锁序。
            targets.require(actor, initial.getTargetType(), initial.getTargetId(), false, true);
            Comment comment = comments.lock(id);
            if (comment == null) throw BusinessException.notFound();
            if (comment.getCreatorId() != actor.id()) throw BusinessException.forbidden();
            comment.disable();
            audit.record(actor.id(), AuditAction.COMMENT_DELETE,
                    AuditTargetType.COMMENT, comment.getId(),
                    relatedType(comment.getTargetType()), comment.getTargetId(),
                    AuditDetails.of("commentId", comment.getId())
                            .add("contentSummary", initial.getComment()));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }
    private static AuditRelatedType relatedType(TargetType type) {
        return switch (type) {
            case TASK -> AuditRelatedType.TASK;
            case JOURNAL -> AuditRelatedType.JOURNAL;
        };
    }
    private static CommentView view(Comment c, long actor, Map<Long, String> names) {
        return new CommentView(c.getId(), c.getComment(), c.getCreatorId(),
                names.getOrDefault(c.getCreatorId(), "用户"), c.getCreatedAt(), c.getCreatorId() == actor);
    }
    public static void pagination(int page, int size) {
        if (page < 0 || size < 1 || size > 100) throw BusinessException.invalid("page", "页码须非负，每页数量须为 1 至 100");
    }
}
