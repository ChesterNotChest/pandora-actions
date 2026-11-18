package com.pandora.server.tests;

import com.pandora.server.repositories.TagRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;

import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * 标签仓储的内存替身：只实现任务创建与标签投影用到的读写。
 *
 * <p>用于验证服务层「校验、去重、保序、同事务保存、响应回读」的行为；真实 JPQL、
 * 行锁与事务回滚仍由 MySQL 集成测试守卫。
 */
final class FakeTagRepository extends TagRepository {

    private final Map<Long, Tag> tags = new LinkedHashMap<>();
    private final List<TagTarget> relations = new ArrayList<>();

    /** 置为 true 时下一次关系保存抛错，用于验证创建失败会向调用方传播。 */
    boolean failNextRelationSave;

    FakeTagRepository() {
        super(null);
    }

    Tag addTag(long id, String content, String color) {
        Tag tag = new Tag(content, color);
        try {
            Field field = Tag.class.getDeclaredField("id");
            field.setAccessible(true);
            field.set(tag, id);
        } catch (ReflectiveOperationException failure) {
            throw new IllegalStateException("无法为测试标签设置标识", failure);
        }
        tags.put(id, tag);
        return tag;
    }

    void disableTag(long id) {
        Tag tag = tags.get(id);
        if (tag == null) throw new IllegalArgumentException("未知测试标签 " + id);
        tag.disable();
    }

    void clear() {
        tags.clear();
        relations.clear();
        failNextRelationSave = false;
    }

    List<TagTarget> relations() {
        return List.copyOf(relations);
    }

    @Override
    public List<Tag> findEnabledByIdsForUpdate(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        return ids.stream()
                .distinct()
                .sorted()
                .map(tags::get)
                .filter(tag -> tag != null && !tag.isDisabled())
                .toList();
    }

    @Override
    public void save(TagTarget relation) {
        if (failNextRelationSave) {
            failNextRelationSave = false;
            throw new IllegalStateException("测试注入的标签关系写入失败");
        }
        relations.add(relation);
    }

    @Override
    public void flush() {
        // 内存替身无需 flush。
    }

    @Override
    public Optional<Tag> lock(long id) {
        Tag tag = tags.get(id);
        return tag == null || tag.isDisabled() ? Optional.empty() : Optional.of(tag);
    }

    @Override
    public List<TagTarget> lockRelations(TargetType type, long targetId) {
        return relations.stream()
                .filter(relation -> relation.getTargetType() == type)
                .filter(relation -> relation.getTargetId() == targetId)
                .toList();
    }

    @Override
    public Map<Long, List<TagView>> forTargets(TargetType type, Collection<Long> targetIds) {
        Map<Long, List<TagView>> result = new HashMap<>();
        relations.stream()
                .filter(relation -> relation.getTargetType() == type)
                .filter(relation -> targetIds.contains(relation.getTargetId()))
                .filter(relation -> !relation.isDisabled())
                .sorted(Comparator.comparingLong(TagTarget::getSelectionOrder)
                        .thenComparingLong(TagTarget::getTagId))
                .forEach(relation -> {
                    Tag tag = tags.get(relation.getTagId());
                    if (tag == null || tag.isDisabled()) return;
                    result.computeIfAbsent(relation.getTargetId(), ignored -> new ArrayList<>())
                            .add(TagView.of(tag));
                });
        result.replaceAll((ignored, values) -> List.copyOf(values));
        return result;
    }
}
