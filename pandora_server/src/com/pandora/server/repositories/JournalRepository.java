package com.pandora.server.repositories;

import com.pandora.server.requests.*;
import com.pandora.server.schema.*;
import jakarta.persistence.EntityManager;
import org.springframework.stereotype.Repository;
import java.time.LocalDate;
import java.util.*;

/** 范围谓词在分页、计数和聚合之前应用；不暴露物理删除入口。 */
@Repository
public class JournalRepository {
    private final EntityManager em;
    public JournalRepository(EntityManager em) { this.em = em; }
    public Journal save(Journal journal) { em.persist(journal); return journal; }
    public Optional<Journal> find(long id) {
        return em.createQuery("select j from Journal j where j.id=:id and j.disabled=false", Journal.class)
                .setParameter("id", id).getResultStream().findFirst();
    }
    public Optional<Journal> daily(long creator, LocalDate date) {
        return em.createQuery("select j from Journal j where j.creatorId=:creator and j.date=:date", Journal.class)
                .setParameter("creator", creator).setParameter("date", date).getResultStream().findFirst();
    }
    public List<JournalView> reportInputs(long creator) {
        return em.createQuery("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date) "
                + "from Journal j where j.creatorId=:creator and j.disabled=false order by j.date,j.id",JournalView.class)
                .setParameter("creator",creator).getResultList();
    }
    public record Scope(long actorId, boolean all, Set<Role> lowerRoles) {
        public Scope { lowerRoles = Set.copyOf(lowerRoles); }
    }
    private static final String FILTER = " from Journal j join User u on u.id=j.creatorId "
            + "where j.disabled=false and j.date between :start and :end "
            + "and (:creator is null or j.creatorId=:creator) "
            + "and (:all=true or j.creatorId=:actor or u.role in :roles)";
    private <T> jakarta.persistence.TypedQuery<T> query(String select, Class<T> type, Scope scope,
                                                     Long creator, LocalDate start, LocalDate end, String suffix) {
        // 空 IN 集合以不存在的职位集合条件替代：roles 用本人职位占位，另加恒假谓词。
        String filter = scope.lowerRoles().isEmpty()
                ? FILTER.replace("u.role in :roles", "(u.role in :roles and 1=0)") : FILTER;
        return em.createQuery(select + filter + suffix, type)
                .setParameter("start", start).setParameter("end", end).setParameter("creator", creator)
                .setParameter("all", scope.all()).setParameter("actor", scope.actorId())
                .setParameter("roles", scope.lowerRoles().isEmpty() ? Set.of(Role.EMPLOYEE) : scope.lowerRoles());
    }
    public long count(Scope scope, long creator, LocalDate start, LocalDate end) {
        return query("select count(j)", Long.class, scope, creator, start, end, "").getSingleResult();
    }
    public List<JournalView> page(Scope scope, long creator, LocalDate start, LocalDate end, int offset, int size) {
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date)",
                JournalView.class, scope, creator, start, end, " order by j.date desc,j.id desc")
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
    public List<JournalDayCount> greenWall(Scope scope, LocalDate start, LocalDate end) {
        return query("select new com.pandora.server.requests.JournalDayCount(j.date,count(j))", JournalDayCount.class,
                scope, null, start, end, " group by j.date order by j.date desc").getResultList();
    }
}
