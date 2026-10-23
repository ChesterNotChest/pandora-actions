package com.pandora.server.repositories;

import com.pandora.server.schema.*;
import jakarta.persistence.*;
import org.springframework.stereotype.Repository;
import java.util.*;

/** 仅暴露持久化、目标分页与逻辑删除所需读取，不提供物理删除。 */
@Repository
public class CommentRepository {
    private final EntityManager em;
    public CommentRepository(EntityManager em) { this.em = em; }
    public Comment save(Comment comment) { em.persist(comment); return comment; }
    public Optional<Comment> find(long id) { return Optional.ofNullable(em.find(Comment.class, id)); }
    public Comment lock(long id) {
        Comment cached = em.find(Comment.class, id);
        if (cached != null) em.detach(cached);
        return em.createQuery("select c from Comment c where c.id=:id", Comment.class)
                .setParameter("id", id).setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultStream().findFirst().orElse(null);
    }
    private static final String FILTER = " from Comment c where c.targetType=:type and c.targetId=:id and c.disabled=false";
    public long count(TargetType type, long id) {
        return em.createQuery("select count(c)" + FILTER, Long.class)
                .setParameter("type", type).setParameter("id", id).getSingleResult();
    }
    public List<Comment> page(TargetType type, long id, int offset, int size) {
        return em.createQuery("select c" + FILTER + " order by c.createdAt,c.id", Comment.class)
                .setParameter("type", type).setParameter("id", id)
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
    public Map<Long, String> authorNames(Collection<Long> ids) {
        if (ids.isEmpty()) return Map.of();
        Map<Long, String> names = new HashMap<>();
        for (Object[] row : em.createQuery("select u.id,u.realName,u.username from User u where u.id in :ids", Object[].class)
                .setParameter("ids", ids).getResultList()) {
            String name = (String) row[1];
            names.put((Long) row[0], name == null || name.isBlank() ? (String) row[2] : name);
        }
        return names;
    }
}
