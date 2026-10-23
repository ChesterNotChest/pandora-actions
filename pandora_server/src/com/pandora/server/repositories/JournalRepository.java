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
    /** 唯一约束串行化并发首次提交；恢复和改写复用同一日志行。 */
    public Journal lockOrCreate(long creator, LocalDate date, String content) {
        em.createNativeQuery("insert into journal(content,creator_id,business_date,disabled) values(:content,:creator,:date,false) "
                + "on duplicate key update id=id")
                .setParameter("content",content).setParameter("creator",creator).setParameter("date",date).executeUpdate();
        Journal journal = lockDaily(creator,date);
        // rewrite 可能已经加载过该实体。脱离后再次锁定加载，保证使用当前读；
        // refresh 可能复用已有锁而退化为快照读，看不到并发首次插入的行。
        em.detach(journal);
        return lockDaily(creator,date);
    }
    private Journal lockDaily(long creator, LocalDate date) {
        return em.createQuery("select j from Journal j where j.creatorId=:creator and j.date=:date",Journal.class)
                .setParameter("creator",creator).setParameter("date",date)
                .setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE).getSingleResult();
    }
    public record Scope(long actorId, boolean all, Set<Long> visibleCreatorIds) {
        public Scope { visibleCreatorIds = Set.copyOf(visibleCreatorIds); }
    }
    private static final String FILTER = " from Journal j "
            + "where j.disabled=false and j.date between :start and :end "
            + "and (:creator is null or j.creatorId=:creator) "
            + "and (:notCreator is null or j.creatorId<>:notCreator) "
            + "and (:all=true or j.creatorId=:actor or j.creatorId in :visible)";
    private <T> jakarta.persistence.TypedQuery<T> query(String select, Class<T> type, Scope scope,
                                                     Long creator, LocalDate start, LocalDate end,
                                                     Long notCreator, String suffix) {
        // 空集合使用恒假分支，避免生成空 IN；本人权限仍由独立分支判断。
        String filter = scope.visibleCreatorIds().isEmpty()
                ? FILTER.replace("j.creatorId in :visible", "(j.creatorId in :visible and 1=0)") : FILTER;
        return em.createQuery(select + filter + suffix, type)
                .setParameter("start", start).setParameter("end", end).setParameter("creator", creator)
                .setParameter("notCreator", notCreator)
                .setParameter("all", scope.all()).setParameter("actor", scope.actorId())
                .setParameter("visible", scope.visibleCreatorIds().isEmpty() ? Set.of(-1L) : scope.visibleCreatorIds());
    }
    public long count(Scope scope, long creator, LocalDate start, LocalDate end) {
        return query("select count(j)", Long.class, scope, creator, start, end, null, "").getSingleResult();
    }
    public List<JournalView> page(Scope scope, long creator, LocalDate start, LocalDate end, int offset, int size) {
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date)",
                JournalView.class, scope, creator, start, end, null, " order by j.date desc,j.id desc")
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
    public List<JournalDayCount> greenWall(Scope scope, LocalDate start, LocalDate end) {
        return query("select new com.pandora.server.requests.JournalDayCount(j.date,count(j))", JournalDayCount.class,
                scope, null, start, end, null, " group by j.date order by j.date desc").getResultList();
    }

    /** 下级日志的总数：可见范围内排除本人，与取页使用同一谓词。 */
    public long countSubordinates(Scope scope, long actorId, LocalDate start, LocalDate end) {
        return query("select count(j)", Long.class, scope, null, start, end, actorId, "").getSingleResult();
    }
    private static final String PERSON_FILTER = " and (:personKeyword is null or j.creatorId in"
            + " (select u.id from User u where locate(lower(:personKeyword),lower(u.realName))>0"
            + " or locate(lower(:personKeyword),lower(u.username))>0))";
    public long countSubordinates(Scope scope, long actorId, LocalDate start, LocalDate end, String keyword) {
        return query("select count(j)", Long.class, scope, null, start, end, actorId, PERSON_FILTER)
                .setParameter("personKeyword", keyword).getSingleResult();
    }
    public List<JournalView> pageSubordinates(Scope scope, long actorId, LocalDate start, LocalDate end,
                                              String keyword, int offset, int size) {
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date)",
                JournalView.class, scope, null, start, end, actorId,
                PERSON_FILTER + " order by j.date desc,j.id desc")
                .setParameter("personKeyword", keyword).setFirstResult(offset).setMaxResults(size).getResultList();
    }

    /** 下级日志的一页：日期倒序，标识兜底。 */
    public List<JournalView> pageSubordinates(Scope scope, long actorId, LocalDate start, LocalDate end,
                                              int offset, int size) {
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date)",
                JournalView.class, scope, null, start, end, actorId, " order by j.date desc,j.id desc")
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
}
