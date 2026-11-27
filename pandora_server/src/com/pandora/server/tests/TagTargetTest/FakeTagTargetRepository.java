package com.pandora.server.tests.TagTargetTest;

import com.pandora.server.tests.TagTest.FakeTagRepository;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 标签关系的内存替身，与 {@link FakeTagRepository} 共享标签定义。 */
public final class FakeTagTargetRepository extends TagTargetRepository {

    private final FakeTagRepository tags;
    private final List<TagTarget> relations = new ArrayList<>();

    /** 置为 true 时下一次关系保存抛错，用于验证创建失败会向调用方传播。 */
    public boolean failNextRelationSave;

    public FakeTagTargetRepository(FakeTagRepository tags) {
        super(null);
        this.tags = tags;
    }

    public void clear() {
        relations.clear();
        failNextRelationSave = false;
    }

    public List<TagTarget> relations() {
        return List.copyOf(relations);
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
                    Tag tag = tags.findTag(relation.getTagId());
                    if (tag == null || tag.isDisabled()) return;
                    result.computeIfAbsent(relation.getTargetId(), ignored -> new ArrayList<>())
                            .add(TagView.of(tag));
                });
        result.replaceAll((ignored, values) -> List.copyOf(values));
        return result;
    }
}
