package com.pandora.server.repositories.JournalRepository;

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
    public Journal save(Journal journal) { em.persist(journal); em.flush(); return journal; }
    public Optional<Journal> find(long id) {
        return em.createQuery("select j from Journal j where j.id=:id and j.disabled=false", Journal.class)
                .setParameter("id", id).getResultStream().findFirst();
    }

    private static final int IN_CHUNK_SIZE = 500;

    /** 按标识集合读取日志，包含 disabled 行；每 500 个标识一条集合查询。 */
    public List<Journal> findAllByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Long> ordered = new ArrayList<>(new LinkedHashSet<>(ids));
        List<Journal> result = new ArrayList<>();
        for (int start = 0; start < ordered.size(); start += IN_CHUNK_SIZE) {
            List<Long> chunk = ordered.subList(start, Math.min(start + IN_CHUNK_SIZE, ordered.size()));
            result.addAll(em.createQuery("select j from Journal j where j.id in :ids", Journal.class)
                    .setParameter("ids", chunk).getResultList());
        }
        return result;
    }

    /** 目标访问使用当前读；锁定时脱离缓存后重新锁读，保持原锁语义。 */
    public Journal findForTargetAccess(long id, boolean lock) {
        if (!lock) return em.find(Journal.class, id);
        Journal result = lockForTargetAccess(id);
        if (result != null) em.detach(result);
        return lockForTargetAccess(id);
    }

    private Journal lockForTargetAccess(long id) {
        return em.createQuery("select e from Journal e where e.id=:id", Journal.class)
                .setParameter("id", id)
                .setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
                .getResultStream().findFirst().orElse(null);
    }

    /** 用户创建的未停用日志标识；供通知收件修正补齐圈定相关目标，只读不参与授权。 */
    public List<Long> activeIdsByCreator(long creator) {
        return em.createQuery("select j.id from Journal j where j.creatorId=:creator and j.disabled=false", Long.class)
                .setParameter("creator", creator).getResultList();
    }
    public Optional<Journal> daily(long creator, LocalDate date) {
        return em.createQuery("select j from Journal j where j.creatorId=:creator and j.date=:date", Journal.class)
                .setParameter("creator", creator).setParameter("date", date).getResultStream().findFirst();
    }

    /**
     * 只取每日日志的稳定身份，不加载正文。
     *
     * <p>供写入前的失败审计意图识别使用：已存在时失败应记 UPDATE 和真实 id；
     * 该查询不加锁、不返回内容，不参与授权，也不改变用户锁/日志锁顺序。
     */
    public Optional<Long> findDailyIdentity(long creator, LocalDate date) {
        return em.createQuery("select j.id from Journal j where j.creatorId=:creator and j.date=:date",
                        Long.class)
                .setParameter("creator", creator).setParameter("date", date)
                .getResultStream().findFirst();
    }
    /**
     * 用数据库当前读锁定某人某业务日的日志行，返回锁后状态。
     *
     * <p>调用方必须先通过用户生命周期行锁把同一人的写入串行化。这里不使用
     * “插入或更新”合并语义：必须能区分本事务是否真的创建了首条记录，否则并发后到
     * 的补写会把首插误当成自己的更新并覆盖正文/标签。
     */
    public Optional<Journal> lockDaily(long creator, LocalDate date) {
        return em.createQuery("select j from Journal j where j.creatorId=:creator and j.date=:date", Journal.class)
                .setParameter("creator", creator).setParameter("date", date)
                .setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
                .getResultStream().findFirst();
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
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date,j.createdAt)",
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
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date,j.createdAt)",
                JournalView.class, scope, null, start, end, actorId,
                PERSON_FILTER + " order by j.date desc,j.id desc")
                .setParameter("personKeyword", keyword).setFirstResult(offset).setMaxResults(size).getResultList();
    }

    /** 下级日志的一页：日期倒序，标识兜底。 */
    public List<JournalView> pageSubordinates(Scope scope, long actorId, LocalDate start, LocalDate end,
                                              int offset, int size) {
        return query("select new com.pandora.server.requests.JournalView(j.id,j.content,j.creatorId,j.date,j.createdAt)",
                JournalView.class, scope, null, start, end, actorId, " order by j.date desc,j.id desc")
                .setFirstResult(offset).setMaxResults(size).getResultList();
    }
}
