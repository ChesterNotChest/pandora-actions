package com.pandora.server.services;

import com.pandora.server.repositories.TagRepository;
import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.util.*;

@Service
public class TagService {
    private final TagRepository tags;
    private final TargetAccess targets;
    public TagService(TagRepository tags, TargetAccess targets) { this.tags = tags; this.targets = targets; }
    @Transactional(readOnly = true)
    public PageResult<TagView> page(int page, int size) {
        CommentService.pagination(page, size);
        long count = tags.count(), offset = (long) page * size;
        return new PageResult<>(offset >= count ? List.of() : tags.page(Math.toIntExact(offset), size),
                page, size, count, offset + size >= count);
    }
    @Transactional
    public TagView create(PermissionEvaluator.UserFact actor, TagWrite request) {
        founder(actor); TagWrite clean = validate(request);
        try { return TagView.of(tags.save(new Tag(clean.content(), clean.colorTagHex()))); }
        catch (org.springframework.dao.DataIntegrityViolationException failure) { throw duplicate(failure); }
    }
    @Transactional
    public TagView edit(PermissionEvaluator.UserFact actor, long id, TagWrite request) {
        founder(actor); TagWrite clean = validate(request);
        Tag tag = tags.lock(id).orElseThrow(BusinessException::notFound);
        tag.edit(clean.content(), clean.colorTagHex());
        try { tags.flush(); }
        catch (org.springframework.dao.DataIntegrityViolationException failure) { throw duplicate(failure); }
        return TagView.of(tag);
    }
    @Transactional
    public void delete(PermissionEvaluator.UserFact actor, long id) {
        founder(actor); Tag tag = tags.lock(id).orElseThrow(BusinessException::notFound);
        tag.disable(); tags.disableRelations(id);
    }
    @Transactional(readOnly = true)
    public boolean editable(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        targets.require(actor, type, id, false, false);
        try {
            targets.require(actor, type, id, true, false);
            return true;
        } catch (BusinessException failure) {
            if (failure.status() == 403 || failure.status() == 409) return false;
            throw failure;
        }
    }
    @Transactional(readOnly = true)
    public List<TagView> selected(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        targets.require(actor, type, id, false, false);
        return tags.forTargets(type, List.of(id)).getOrDefault(id, List.of());
    }
    @Transactional
    public List<TagView> mark(PermissionEvaluator.UserFact actor, TargetType type, long id, long tagId, boolean add) {
        tags.lock(tagId).orElseThrow(BusinessException::notFound);
        targets.require(actor, type, id, true, true);
        List<TagTarget> relations = tags.lockRelations(type, id);
        TagTarget existing = relations.stream().filter(r -> r.getTagId() == tagId).findFirst().orElse(null);
        if (add && (existing == null || existing.isDisabled())) {
            long order = Math.addExact(relations.stream().mapToLong(TagTarget::getSelectionOrder).max().orElse(0), 1);
            if (existing == null) tags.save(new TagTarget(tagId, type, id, order)); else existing.restore(order);
        } else if (!add && existing != null) existing.disable();
        return tags.forTargets(type, List.of(id)).getOrDefault(id, List.of());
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
