package com.pandora.server.tests.TagTest;

import com.pandora.server.tests.TagTargetTest.FakeTagTargetRepository;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.TagRepository.TagRepository;

import java.lang.reflect.Field;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import com.pandora.server.schema.Tag;

/**
 * 标签定义的内存替身：只实现 Tag 的校验与读写。
 *
 * <p>标签关系由 {@link FakeTagTargetRepository} 单独替身，服务层测试按唯一表
 * 一仓储拆分后分别注入。真实 JPQL、行锁与事务回滚仍由 MySQL 集成测试守卫。
 */
public final class FakeTagRepository extends TagRepository {

    private final Map<Long, Tag> tags = new LinkedHashMap<>();

    public FakeTagRepository() {
        super(null);
    }

    public Tag addTag(long id, String content, String color) {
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

    public void disableTag(long id) {
        Tag tag = tags.get(id);
        if (tag == null) throw new IllegalArgumentException("未知测试标签 " + id);
        tag.disable();
    }

    public Tag findTag(long id) {
        return tags.get(id);
    }

    public void clear() {
        tags.clear();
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
    public Optional<Tag> lock(long id) {
        Tag tag = tags.get(id);
        return tag == null || tag.isDisabled() ? Optional.empty() : Optional.of(tag);
    }

    @Override
    public void flush() {
        // 内存替身无需 flush。
    }
}
