package com.pandora.server.repositories.CommentRepository;
import com.pandora.server.repositories.CommentRepository.CommentRepository;

import com.pandora.server.schema.*;
import jakarta.persistence.*;
import org.springframework.stereotype.Repository;
import java.util.*;

/** 评论仅追加与读取，不暴露删除、停用、恢复或可写实体的查询方法。 */
@Repository
public class CommentRepository {
    private final EntityManager em;
    public CommentRepository(EntityManager em) { this.em = em; }
    public Comment save(Comment comment) { em.persist(comment); return comment; }
    private static final String FILTER = " from Comment c where c.targetType=:type and c.targetId=:id and c.legacyDisabled=false";
    public long count(TargetType type, long id) {
        return em.createQuery("select count(c)" + FILTER, Long.class)
                .setParameter("type", type).setParameter("id", id).getSingleResult();
    }
    public List<Comment> page(TargetType type, long id, int offset, int size) {
        return em.createQuery("select c" + FILTER + " order by c.createdAt,c.id", Comment.class)
                .setParameter("type", type).setParameter("id", id)
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
    /** Only authors of effective comments on this exact target are participants. */
    public Set<Long> participantIds(TargetType type, long id) {
        return new LinkedHashSet<>(em.createQuery("select distinct c.creatorId" + FILTER, Long.class)
                .setParameter("type", type).setParameter("id", id).getResultList());
    }

    private static final int IN_CHUNK_SIZE = 500;

    /** 按评论标识批量读取仍有效的评论；每 500 个标识一条集合查询。 */
    public List<Comment> findActiveByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Long> ordered = new ArrayList<>(new LinkedHashSet<>(ids));
        List<Comment> result = new ArrayList<>();
        for (int start = 0; start < ordered.size(); start += IN_CHUNK_SIZE) {
            List<Long> chunk = ordered.subList(start, Math.min(start + IN_CHUNK_SIZE, ordered.size()));
            result.addAll(em.createQuery("select c from Comment c where c.id in :ids and c.legacyDisabled=false",
                    Comment.class).setParameter("ids", chunk).getResultList());
        }
        return result;
    }

    /** 按目标类型与目标标识集合批量读取有效评论者；结果行形状为 [targetId, creatorId]。 */
    public List<Object[]> participantRows(TargetType type, Collection<Long> targetIds) {
        if (type == null || targetIds == null || targetIds.isEmpty()) return List.of();
        List<Long> ordered = new ArrayList<>(new LinkedHashSet<>(targetIds));
        List<Object[]> result = new ArrayList<>();
        for (int start = 0; start < ordered.size(); start += IN_CHUNK_SIZE) {
            List<Long> chunk = ordered.subList(start, Math.min(start + IN_CHUNK_SIZE, ordered.size()));
            result.addAll(em.createQuery("select distinct c.targetId, c.creatorId from Comment c "
                            + "where c.targetType=:type and c.targetId in :ids and c.legacyDisabled=false",
                    Object[].class).setParameter("type", type).setParameter("ids", chunk).getResultList());
        }
        return result;
    }

    /** 某作者在指定目标类型上发过有效评论的目标标识；供通知收件修正补齐圈定相关目标。 */
    public List<Long> targetIdsByAuthor(TargetType type, long author) {
        return em.createQuery("select distinct c.targetId from Comment c "
                + "where c.targetType=:type and c.creatorId=:author and c.legacyDisabled=false "
                + "order by c.targetId", Long.class)
                .setParameter("type", type).setParameter("author", author).getResultList();
    }
    public boolean contains(TargetType type, long id, long commentId) {
        return em.createQuery("select count(c)" + FILTER + " and c.id=:comment", Long.class)
                .setParameter("type", type).setParameter("id", id).setParameter("comment", commentId)
                .getSingleResult() > 0;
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
