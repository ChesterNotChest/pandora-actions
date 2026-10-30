package com.pandora.server.repositories;

import com.pandora.server.schema.*;
import com.pandora.server.requests.TagView;
import jakarta.persistence.*;
import org.springframework.stereotype.Repository;
import java.util.*;

@Repository
public class TagRepository {
    private final EntityManager em;
    public TagRepository(EntityManager em) { this.em = em; }
    public Tag save(Tag tag) { em.persist(tag); em.flush(); return tag; }
    public void flush() { em.flush(); }
    public Optional<Tag> lock(long id) {
        Tag tag = lockedTag(id);
        if (tag != null) em.detach(tag);
        tag = lockedTag(id);
        return Optional.ofNullable(tag).filter(t -> !t.isDisabled());
    }
    private Tag lockedTag(long id) {
        return em.createQuery("select t from Tag t where t.id=:id", Tag.class)
                .setParameter("id", id).setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultStream().findFirst().orElse(null);
    }
    public long count() {
        return em.createQuery("select count(t) from Tag t where t.disabled=false", Long.class).getSingleResult();
    }
    public List<TagView> page(int offset, int size) {
        return em.createQuery("select t from Tag t where t.disabled=false order by t.id", Tag.class)
                .setFirstResult(offset).setMaxResults(size).getResultStream().map(TagView::of).toList();
    }
    /** 按标识读取仍有效的标签，供日志创建时校验初始标签；不创建标签。 */
    public List<Tag> findEnabledByIds(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        return em.createQuery("select t from Tag t where t.id in :ids and t.disabled=false", Tag.class)
                .setParameter("ids", ids).getResultList();
    }

    /**
     * 按标识升序锁定仍有效的标签，供任务创建时原子绑定初始标签。
     *
     * <p>固定加锁顺序避免两个创建事务以不同顺序锁同一批标签而死锁；标签删除也锁
     * 对应行，因此创建事务要么先提交、删除随后失效关系，要么等删除提交后看到停用
     * 并整体拒绝，不会留下指向已停用标签的有效关系。
     */
    public List<Tag> findEnabledByIdsForUpdate(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        return em.createQuery("select t from Tag t where t.id in :ids and t.disabled=false order by t.id", Tag.class)
                .setParameter("ids", ids)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultList();
    }
    public List<TagTarget> lockRelations(TargetType type, long targetId) {
        return em.createQuery("select r from TagTarget r where r.targetType=:type and r.targetId=:id order by r.selectionOrder,r.id", TagTarget.class)
                .setParameter("type", type).setParameter("id", targetId)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE).getResultList();
    }
    public void save(TagTarget relation) { em.persist(relation); }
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
