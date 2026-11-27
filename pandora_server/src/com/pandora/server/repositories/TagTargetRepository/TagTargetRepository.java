package com.pandora.server.repositories.TagTargetRepository;

import com.pandora.server.repositories.TagRepository.TagRepository;

import com.pandora.server.requests.TagView;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 任务/日志标签关系的唯一仓储；标签定义本身由 {@link TagRepository} 管理。 */
@Repository
public class TagTargetRepository {

    private final EntityManager em;

    public TagTargetRepository(EntityManager em) {
        this.em = em;
    }

    public void save(TagTarget relation) {
        em.persist(relation);
    }

    public List<TagTarget> lockRelations(TargetType type, long targetId) {
        return em.createQuery("select r from TagTarget r where r.targetType=:type "
                        + "and r.targetId=:id order by r.selectionOrder,r.id", TagTarget.class)
                .setParameter("type", type).setParameter("id", targetId)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE).getResultList();
    }

    public void disableRelations(long tagId) {
        em.createQuery("update TagTarget r set r.disabled=true where r.tagId=:id")
                .setParameter("id", tagId).executeUpdate();
    }

    /** 单次按当前页目标批量投影；不加载目标实体，也不复制标签定义。 */
    public Map<Long, List<TagView>> forTargets(TargetType type, Collection<Long> targetIds) {
        if (targetIds.isEmpty()) return Map.of();
        Map<Long, List<TagView>> result = new HashMap<>();
        for (Object[] row : em.createQuery("select r.targetId,t.id,t.content,t.colorTagHex from TagTarget r, Tag t "
                + "where r.tagId=t.id and r.targetType=:type and r.targetId in :ids "
                + "and r.disabled=false and t.disabled=false order by r.selectionOrder,r.id", Object[].class)
                .setParameter("type", type).setParameter("ids", targetIds).getResultList()) {
            result.computeIfAbsent((Long) row[0], ignored -> new ArrayList<>())
                    .add(new TagView((Long) row[1], (String) row[2], (String) row[3]));
        }
        result.replaceAll((id, tags) -> List.copyOf(tags));
        return result;
    }
}
