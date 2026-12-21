package com.pandora.server.repositories.CustomerRepository;

import com.pandora.server.schema.Customer;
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
 * 客户表的数据访问。
 *
 * <p>刻意继承 {@link Repository} 而不是 {@code JpaRepository}：客户没有删除能力，
 * 不向调用方暴露物理删除。列表、投影与锁由后续客户服务按场景补充查询。
 */
public interface CustomerRepository extends Repository<Customer, Long> {

    Customer save(Customer customer);

    Optional<Customer> findById(Long id);

    @Query("select c from Customer c where c.id in :ids")
    List<Customer> findByIdInChunk(@Param("ids") Collection<Long> ids);

    default List<Customer> findByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) return List.of();
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(ids));
        List<Customer> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findByIdInChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size()))));
        }
        return result;
    }

    boolean existsById(Long id);

    @Query(value = "select * from customer where binary trim(name) = binary :name order by id", nativeQuery = true)
    List<Customer> findImportMatches(@Param("name") String name);

    @Query(value = "select * from customer where binary trim(name) = binary :name order by id for update", nativeQuery = true)
    List<Customer> lockImportMatches(@Param("name") String name);

    /** 客户资料、合同、授权写入统一先锁客户行，避免同一客户的写事实交错。 */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select c from Customer c where c.id=:id")
    Optional<Customer> lockById(@Param("id") long id);

    /**
     * 先按授权集合过滤再分页；visibleUserId 为 null 表示创始人全量。
     * pattern 已由服务层做 !、%、_ 转义并以 ! 为 ESCAPE。
     */
    @Query("select c from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "(:visibleUserId is null or exists (select cu.id from CustomerUser cu "
            + "where cu.customerId=c.id and cu.userId=:visibleUserId and (cu.revokeAt is null or :now < cu.revokeAt))) "
            + "order by c.name asc, c.id asc")
    List<Customer> searchPage(@Param("pattern") String pattern,
                              @Param("visibleUserId") Long visibleUserId,
                              @Param("now") java.time.Instant now,
                              Pageable pageable);

    @Query("select count(c) from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "(:customerType is null or c.customerType = :customerType) and "
            + "(:visibleUserId is null or exists (select cu.id from CustomerUser cu "
            + "where cu.customerId=c.id and cu.userId=:visibleUserId and (cu.revokeAt is null or :now < cu.revokeAt)))")
    long countSearch(@Param("pattern") String pattern,
                     @Param("visibleUserId") Long visibleUserId,
                     @Param("now") java.time.Instant now,
                     @Param("customerType") com.pandora.server.schema.CustomerType customerType);

    /**
     * 目录有序分页：按 (分组, 目录键, 原名字节, 标识) 全列排序，
     * 与分组位置的计数前缀和共用同一可见/关键词谓词，保证位置与明细同序。
     */
    @Query("select c from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "(:customerType is null or c.customerType = :customerType) and "
            + "(:visibleUserId is null or exists (select cu.id from CustomerUser cu "
            + "where cu.customerId=c.id and cu.userId=:visibleUserId and (cu.revokeAt is null or :now < cu.revokeAt))) "
            + "order by c.directoryGroup asc, c.directoryKey asc, c.directoryNameBytes asc, c.id asc")
    List<Customer> searchDirectoryPage(@Param("pattern") String pattern,
                                       @Param("visibleUserId") Long visibleUserId,
                                       @Param("now") java.time.Instant now,
                                       @Param("customerType") com.pandora.server.schema.CustomerType customerType,
                                       Pageable pageable);

    /**
     * 目录分组聚合：对可见且名称命中的集合按分组计数，并以窗口函数计算各组
     * 首条的全局从 0 起下标。结果行形状为 [group(int), count(long), firstOffset(long)]。
     */
    @Query(value = "select grp, cnt, first_offset from ("
            + " select directory_group as grp, count(*) as cnt, min(rn) - 1 as first_offset"
            + " from ("
            + "   select directory_group,"
            + "     row_number() over (order by directory_group, directory_key,"
            + "       directory_name_bytes, id) as rn"
            + "   from customer c"
            + "   where (:pattern is null or c.name like :pattern escape '!') and "
            + "(:customerType is null or c.customer_type = :customerType) and "
            + "(:visibleUserId is null or exists (select 1 from customer_user cu "
            + "where cu.customer_id=c.id and cu.user_id=:visibleUserId "
            + "and (cu.revoke_at is null or :now < cu.revoke_at)))"
            + " ) ranked"
            + " group by directory_group"
            + " ) sections"
            + " order by first_offset",
            nativeQuery = true)
    List<Object[]> aggregateDirectorySections(@Param("pattern") String pattern,
                                              @Param("visibleUserId") Long visibleUserId,
                                              @Param("now") java.time.Instant now,
                                              @Param("customerType") com.pandora.server.schema.CustomerType customerType);

    /**
     * 任务候选：只以本人当前有效 customer_user 关系为入口，再按名称字面包含过滤。
     * 权限过滤、关键词、排序、分页与 count 共用同一谓词；绑定状态不扩大范围。
     */
    @Query("select c from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "exists (select cu.id from CustomerUser cu where cu.customerId=c.id"
            + " and cu.userId=:actorId and (cu.revokeAt is null or :now < cu.revokeAt)) "
            + "order by c.name asc, c.id asc")
    List<Customer> findAuthorizedCandidates(@Param("pattern") String pattern,
                                            @Param("actorId") long actorId,
                                            @Param("now") java.time.Instant now,
                                            Pageable pageable);

    @Query("select count(c) from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "exists (select cu.id from CustomerUser cu where cu.customerId=c.id"
            + " and cu.userId=:actorId and (cu.revokeAt is null or :now < cu.revokeAt))")
    long countAuthorizedCandidates(@Param("pattern") String pattern,
                                   @Param("actorId") long actorId,
                                   @Param("now") java.time.Instant now);

    /**
     * 任务内客户集合：有效 customer_task 与本人有效 customer_user 的交集。
     * 两侧谓词都在分页、排序与 count 之前完成；创始人也不因客户 mng 扩大范围。
     */
    @Query("select c from Customer c where "
            + "exists (select ct.id from CustomerTask ct where ct.customerId=c.id"
            + " and ct.taskId=:taskId and ct.disabledAt is null) and "
            + "exists (select cu.id from CustomerUser cu where cu.customerId=c.id"
            + " and cu.userId=:actorId and (cu.revokeAt is null or :now < cu.revokeAt)) "
            + "order by c.name asc, c.id asc")
    List<Customer> findTaskCustomers(@Param("taskId") long taskId,
                                     @Param("actorId") long actorId,
                                     @Param("now") java.time.Instant now,
                                     Pageable pageable);

    @Query("select count(c) from Customer c where "
            + "exists (select ct.id from CustomerTask ct where ct.customerId=c.id"
            + " and ct.taskId=:taskId and ct.disabledAt is null) and "
            + "exists (select cu.id from CustomerUser cu where cu.customerId=c.id"
            + " and cu.userId=:actorId and (cu.revokeAt is null or :now < cu.revokeAt))")
    long countTaskCustomers(@Param("taskId") long taskId, @Param("actorId") long actorId,
                            @Param("now") java.time.Instant now);
}
