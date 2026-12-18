package com.pandora.server.repositories.CustomerLiaisonRepository;

import com.pandora.server.schema.Liaison;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 客户对接记录的数据访问。
 *
 * <p>候选读取只暴露保存、可见分页/计数与单条定位；审核使用行锁重读。
 * 作者姓名为一次 {@code left join User} 投影；不按作者状态过滤。
 */
public interface CustomerLiaisonRepository extends Repository<Liaison, Long> {

    Liaison save(Liaison liaison);

    Optional<Liaison> findById(Long id);

    @Query("select l from Liaison l where l.id in :ids")
    List<Liaison> findByIdInChunk(@Param("ids") Collection<Long> ids);

    default List<Liaison> findByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(ids));
        List<Liaison> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findByIdInChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size()))));
        }
        return result;
    }

    Optional<Liaison> findByIdAndCustomerId(Long id, Long customerId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select l from Liaison l where l.id=:id and l.customerId=:customerId")
    Optional<Liaison> findByIdAndCustomerIdForUpdate(@Param("id") long id,
                                                     @Param("customerId") long customerId);

    long countByCustomerId(Long customerId);

    /** 可见记录总数：创始人全部；其他人员 APPROVED 或本人书写。 */
    @Query("select count(l) from Liaison l where l.customerId=:customerId "
            + "and (:viewAll=true or l.status=com.pandora.server.schema.LiaisonStatus.APPROVED "
            + "or l.authorUserId=:actor)")
    long countVisible(@Param("customerId") long customerId,
                      @Param("actor") long actor,
                      @Param("viewAll") boolean viewAll);

    /** 稳定排序中排在目标之前的可见记录数：时间更晚，或同时间且 id 更大。 */
    @Query("select count(l) from Liaison l where l.customerId=:customerId "
            + "and (:viewAll=true or l.status=com.pandora.server.schema.LiaisonStatus.APPROVED "
            + "or l.authorUserId=:actor) "
            + "and (l.liaisonAt > :liaisonAt or (l.liaisonAt = :liaisonAt and l.id > :id))")
    long countVisibleAhead(@Param("customerId") long customerId,
                           @Param("actor") long actor,
                           @Param("viewAll") boolean viewAll,
                           @Param("liaisonAt") java.time.Instant liaisonAt,
                           @Param("id") long id);

    /** 作者姓名投影；返回 null 时由调用方回退为作者用户标识。 */
    @Query("select u.realName from User u where u.id=:authorId")
    String findAuthorName(@Param("authorId") long authorId);

    /** 稳定分页顺序与可见状态谓词同源：liaisonAt DESC, id DESC。 */
    @Query("select l, u.realName from Liaison l "
            + "left join User u on u.id=l.authorUserId "
            + "where l.customerId=:customerId "
            + "and (:viewAll=true or l.status=com.pandora.server.schema.LiaisonStatus.APPROVED "
            + "or l.authorUserId=:actor) "
            + "order by l.liaisonAt desc, l.id desc")
    List<Object[]> findPageVisibleWithAuthorName(@Param("customerId") long customerId,
                                                 @Param("actor") long actor,
                                                 @Param("viewAll") boolean viewAll,
                                                 Pageable pageable);

    /**
     * 兼容既有读取路径的稳定分页；新状态过滤应使用
     * {@link #findPageVisibleWithAuthorName}。
     */
    @Query("select l, u.realName from Liaison l "
            + "left join User u on u.id=l.authorUserId "
            + "where l.customerId=:customerId "
            + "order by l.liaisonAt desc, l.id desc")
    List<Object[]> findPageWithAuthorName(@Param("customerId") long customerId,
                                          Pageable pageable);
}
