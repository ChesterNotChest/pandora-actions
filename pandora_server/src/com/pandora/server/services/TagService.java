package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.NotificationModule.OrganizationFactCorrection;




import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;
import com.pandora.server.schema.Tag;

@Service
public class TagService {
    @Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateTaskReads() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
    }
    @Autowired
    private com.pandora.server.services.TaskModule.TaskWriteDepartmentLock taskWriteLock;
    private final TagRepository tags;
    private final TagTargetRepository tagTargets;
    private final TargetAccess targets;
    private final AdminAuditRecorder audit;

    /**
     * 任务标签也是任务编辑：写成功后要重新判定审核。期刊与其它目标不经过这里，
     * 因此按目标类型分派；兼容构造器不装配它（仅测试替身使用）。
     */
    private final TaskReviewReopener taskReview;

    /** 修正编排统一端口（D8）：任务标签实际变更经统一入口刷新；直构测试替身为 null。 */
    @Autowired(required = false)
    private com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection;

    /** 既有直接构造测试兼容；生产装配使用带审计的构造器。 */
    @Deprecated
    public TagService(TagRepository tags, TagTargetRepository tagTargets, TargetAccess targets) {
        this(tags, tagTargets, targets, AdminAuditRecorder.NOOP, null);
    }

    @Autowired
    public TagService(TagRepository tags, TagTargetRepository tagTargets, TargetAccess targets,
                      AdminAuditRecorder audit, TaskReviewReopener taskReview) {
        this.tags = tags; this.tagTargets = tagTargets; this.targets = targets;
        this.audit = audit; this.taskReview = taskReview;
    }

    @Transactional(readOnly = true)
    public PageResult<TagView> page(int page, int size) {
        CommentService.pagination(page, size);
        long count = tags.count(), offset = (long) page * size;
        if (offset >= count || com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, count, true);
        }
        return new PageResult<>(tags.page(Math.toIntExact(offset), size),
                page, size, count, offset + size >= count);
    }

    @Transactional
    public TagView create(PermissionEvaluator.UserFact actor, TagWrite request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TAG_CREATE, null, AuditSnapshot.empty());
        try {
            founder(actor); TagWrite clean = validate(request);
            TagView created;
            Tag saved;
            try {
                saved = tags.save(new Tag(clean.content(), clean.colorTagHex()));
                created = TagView.of(saved);
            } catch (org.springframework.dao.DataIntegrityViolationException failureEx) {
                throw duplicate(failureEx);
            }
            // 审计不在唯一键捕获范围内：审计失败必须冒泡并回滚业务，不能被误映射成标签重名。
            audit.record(actor.id(), AuditAction.TAG_CREATE, created.tagId(),
                    AuditSnapshot.empty(), AuditSnapshots.tag(saved));
            return created;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    @Transactional
    public TagView edit(PermissionEvaluator.UserFact actor, long id, TagWrite request) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TAG_UPDATE, id,
                AuditSnapshot.empty());
        try {
            founder(actor); TagWrite clean = validate(request);
            Tag tag = tags.lock(id).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.tag(tag);
            failure = failure.withBefore(before);
            tag.edit(clean.content(), clean.colorTagHex());
            invalidateTaskReads();
            try { tags.flush(); }
            catch (org.springframework.dao.DataIntegrityViolationException failureEx) {
                throw duplicate(failureEx);
            }
            audit.record(actor.id(), AuditAction.TAG_UPDATE, id,
                    before, AuditSnapshots.tag(tag));
            return TagView.of(tag);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    @Transactional
    public void delete(PermissionEvaluator.UserFact actor, long id) {
        AuditEvent failure = AuditEvent.failure(actor.id(), AuditAction.TAG_DISABLE, id, AuditSnapshot.empty());
        try {
            founder(actor); Tag tag = tags.lock(id).orElseThrow(BusinessException::notFound);
            AuditSnapshot before = AuditSnapshots.tag(tag);
            failure = failure.withBefore(before);
            tag.disable(); tagTargets.disableRelations(id);
            invalidateTaskReads();
            audit.record(actor.id(), AuditAction.TAG_DISABLE, id,
                    before, AuditSnapshots.tag(tag));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    @Transactional(readOnly = true)
    public boolean editable(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        targets.require(actor, type, id, false, false);
        return targets.canEdit(actor, type, id);
    }

    @Transactional(readOnly = true)
    public List<TagView> selected(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        targets.require(actor, type, id, false, false);
        return tagTargets.forTargets(type, List.of(id)).getOrDefault(id, List.of());
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public List<TagView> mark(PermissionEvaluator.UserFact actor, TargetType type, long id,
                              long tagId, boolean add) {
        AuditEvent failure = AuditEvent.failure(actor.id(),
                add ? AuditAction.TAG_TARGET_ADD : AuditAction.TAG_TARGET_REMOVE,
                auditTarget(type), id, AuditRelatedType.TAG, tagId,
                AuditSnapshot.empty());
        try {
            com.pandora.server.services.TaskModule.TaskWriteDepartmentLock.PreparedTaskWrite prepared = null;
            if (type == TargetType.TASK && taskWriteLock != null)
                prepared = taskWriteLock.prepareTaskWrite(id, List.of(actor.id()));
            Tag tag = tags.lock(tagId).orElseThrow(BusinessException::notFound);
            if (prepared == null) {
                targets.require(actor, type, id, true, true);
            } else {
                targets.require(actor, type, id, true, true, prepared);
            }
            List<TagTarget> relations = tagTargets.lockRelations(type, id);
            TagTarget existing = relations.stream().filter(r -> r.getTagId() == tagId).findFirst().orElse(null);
            boolean selectedBefore = existing != null && !existing.isDisabled();
            AuditSnapshot before = AuditSnapshot.of("tagName", tag.getContent())
                    .put("selected", selectedBefore);
            failure = failure.withBefore(before);
            boolean changed = false;
            if (add && (existing == null || existing.isDisabled())) {
                long order = Math.addExact(relations.stream().mapToLong(TagTarget::getSelectionOrder).max().orElse(0), 1);
                if (existing == null) tagTargets.save(new TagTarget(tagId, type, id, order)); else existing.restore(order);
                changed = true;
            } else if (!add && existing != null && !existing.isDisabled()) {
                existing.disable();
                changed = true;
            }
            // 跨业务日或权限变化时仍按目标修改资格拒绝，事务回滚标记变更。
            targets.require(actor, type, id, true, false);
            // 任务标签属于编辑：集合真的变了就重新判定；原样重放不改变状态。
            if (changed && type == TargetType.TASK) {
                invalidateTaskReads();
                if (taskReview != null) taskReview.afterEdit(id,actor.id());
            }
            // 修正编排末位（D8）：任务标签实际变更经统一端口刷新收件关系（受影响人员由端口定位）。
            if (changed && type == TargetType.TASK && factCorrection != null) {
                factCorrection.taskWritten(id, actor.id());
            }
            AuditAction action = add ? AuditAction.TAG_TARGET_ADD : AuditAction.TAG_TARGET_REMOVE;
            audit.record(actor.id(), action, auditTarget(type), id, AuditRelatedType.TAG, tagId,
                    before, AuditSnapshot.of("tagName", tag.getContent())
                            .put("selected", add));
            return tagTargets.forTargets(type, List.of(id)).getOrDefault(id, List.of());
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    @Transactional(isolation = Isolation.READ_COMMITTED)
    public List<TagView> reorder(PermissionEvaluator.UserFact actor, TargetType type, long id,
                                 List<Long> tagIds) {
        if (tagIds == null || tagIds.stream().anyMatch(tagId -> tagId == null || tagId <= 0)
                || new HashSet<>(tagIds).size() != tagIds.size()) {
            throw BusinessException.invalid("tagIds", "请选择不重复的有效标签");
        }
        com.pandora.server.services.TaskModule.TaskWriteDepartmentLock.PreparedTaskWrite prepared = null;
        if (type == TargetType.TASK && taskWriteLock != null) {
            prepared = taskWriteLock.prepareTaskWrite(id, List.of(actor.id()));
        }
        if (prepared == null) {
            targets.require(actor, type, id, true, true);
        } else {
            targets.require(actor, type, id, true, true, prepared);
        }
        Map<Long, TagTarget> active = new HashMap<>();
        for (TagTarget relation : tagTargets.lockRelations(type, id)) {
            if (!relation.isDisabled()) active.put(relation.getTagId(), relation);
        }
        if (!active.keySet().equals(new HashSet<>(tagIds))) {
            throw new BusinessException("STATE_CONFLICT", 409, "已选标签发生变化，请刷新后重试",
                    Map.of("tagIds", "已选标签发生变化"));
        }
        boolean changed = false;
        for (int index = 0; index < tagIds.size(); index++) {
            changed |= active.get(tagIds.get(index)).getSelectionOrder() != index + 1L;
            active.get(tagIds.get(index)).reorder(index + 1L);
        }
        targets.require(actor, type, id, true, false);
        if (changed && type == TargetType.TASK) invalidateTaskReads();
        return tagTargets.forTargets(type, List.of(id)).getOrDefault(id, List.of());
    }

    private static AuditTargetType auditTarget(TargetType type) {
        return switch (type) {
            case TASK -> AuditTargetType.TASK;
            case JOURNAL -> AuditTargetType.JOURNAL;
            case CUSTOMER_LIAISON -> throw BusinessException.invalid("targetType", "目标类型不支持");
        };
    }

    private static BusinessException duplicate(org.springframework.dao.DataIntegrityViolationException failure) {
        for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
            if (cause instanceof java.sql.SQLException sql && sql.getErrorCode() == 1062
                    && sql.getMessage().contains("uq_tag_active_name"))
                return new BusinessException("STATE_CONFLICT", 409, "标签名称已存在", Map.of("content", "标签名称已存在"));
        }
        throw failure;
    }

    private static void founder(PermissionEvaluator.UserFact actor) {
        if (actor.role() != Role.FOUNDER) throw BusinessException.forbidden();
    }

    private static TagWrite validate(TagWrite request) {
        String name = request.content() == null ? "" : request.content().strip();
        if (name.isBlank() || name.length() > 1000000) throw BusinessException.invalid("content", "标签名称须为 1 至 1000000 字符");
        if (request.colorTagHex() == null || !request.colorTagHex().matches("#[0-9a-fA-F]{6}"))
            throw BusinessException.invalid("colorTagHex", "颜色须采用 #RRGGBB 格式");
        return new TagWrite(name, request.colorTagHex().toUpperCase(Locale.ROOT));
    }
}
