package com.pandora.server.repositories.CustomerUserRepository;

import com.pandora.server.requests.CustomerUserGrantSnapshot;
import com.pandora.server.schema.CustomerUser;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 客户—用户授权关系的数据访问。
 *
 * <p>人工撤销只写 {@code disabled_at}；物理删除仅限收回时间到期的清理路径，
 * 由窄条件删除完成。同一对标识至多一行。所有“有效授权”判断共用同一谓词：
 * {@code disabled_at IS NULL AND (revoke_at IS NULL OR :now < revoke_at)}，
 * {@code now} 由服务层按注入 Clock 取一次毫秒时刻，查询不写库。
 */
public interface CustomerUserRepository extends Repository<CustomerUser, Long> {

    CustomerUser save(CustomerUser relation);

    Optional<CustomerUser> findById(Long id);

    /** 同一客户与用户的任意状态关系行（含已撤销），只读路径复用。 */
    Optional<CustomerUser> findByCustomerIdAndUserId(Long customerId, Long userId);

    /**
     * 客户行锁之后的任意状态当前读。
     *
     * <p>授权写入/撤销在等待 customer 锁前可能已建立 RR 快照；普通 SELECT 会继续
     * 看到旧关系，甚至看不到等待期间新建/重授并已提交的行。本查询用 FOR UPDATE
     * 读取当前行（含 disabled），让创建/更新/重授/撤销在锁后基于最新事实决策。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select cu from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId")
    Optional<CustomerUser> findByCustomerIdAndUserIdForUpdate(
            @Param("customerId") long customerId, @Param("userId") long userId);

    /** 到期清理的行锁当前读；只按 id 定位，与 pair 查询互不干扰。 */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select cu from CustomerUser cu where cu.id=:id")
    Optional<CustomerUser> findRowByIdForUpdate(@Param("id") long id);

    /** 某客户当前有效（共用谓词）的授权人员，按 userId ASC, id ASC。 */
    @Query("select cu from CustomerUser cu where cu.customerId=:customerId "
            + "and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt) "
            + "order by cu.userId asc, cu.id asc")
    List<CustomerUser> findActiveAtByCustomerIdOrderByUserIdAscIdAsc(
            @Param("customerId") long customerId, @Param("now") Instant now);

    /** 某客户有效关系计数（共用谓词）；与名单分页同源。 */
    @Query("select count(cu) from CustomerUser cu where cu.customerId=:customerId "
            + "and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt)")
    long countActiveAtByCustomerId(@Param("customerId") long customerId,
                                   @Param("now") Instant now);

    /** 创始人维护名单（includeInactive=true）：客户全部关系行，按 userId ASC, id ASC。 */
    long countByCustomerId(long customerId);

    List<CustomerUser> findByCustomerIdOrderByUserIdAscIdAsc(long customerId, Pageable pageable);

    /** 某客户当前有效授权名单，一次批量带出 app_user.real_name（共用谓词）。 */
    @Query("select cu, u.realName from CustomerUser cu "
            + "left join User u on u.id=cu.userId "
            + "where cu.customerId=:customerId and cu.disabledAt is null "
            + "and (cu.revokeAt is null or :now < cu.revokeAt) "
            + "order by cu.userId asc, cu.id asc")
    List<Object[]> findActiveRowsByCustomerId(@Param("customerId") long customerId,
                                              @Param("now") Instant now,
                                              Pageable pageable);

    /**
     * 写成功后的单条姓名回填；只读取该客户当前有效关系（共用谓词）。
     *
     * <p>返回列表而非 {@code Optional<Object[]>}：Spring Data 对单结果数组的
     * 包装会把两列退化成第一列，列表形式保留 {@code [CustomerUser, name]} 的真实
     * 行形状；调用方取首行，不逐条查询。
     */
    @Query("select cu, u.realName from CustomerUser cu "
            + "left join User u on u.id=cu.userId "
            + "where cu.customerId=:customerId and cu.userId=:userId "
            + "and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt)")
    List<Object[]> findActiveRowByCustomerIdAndUserId(
            @Param("customerId") long customerId, @Param("userId") long userId,
            @Param("now") Instant now);

    /** 单条任意状态关系的姓名回填；维护名单（含撤销/到期行）使用，不做有效谓词过滤。 */
    @Query("select cu, u.realName from CustomerUser cu "
            + "left join User u on u.id=cu.userId "
            + "where cu.customerId=:customerId and cu.userId=:userId")
    List<Object[]> findRowByCustomerIdAndUserId(
            @Param("customerId") long customerId, @Param("userId") long userId);

    /**
     * 非锁定的标量预检：判断本人是否仍有该客户的有效授权（共用谓词）。
     *
     * <p>不把 {@link CustomerUser} 实体载入一级缓存，避免锁后读取复用旧快照。
     * 最终写入前的资格仍以带锁的当前读为准。
     */
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId"
            + " and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt)")
    Optional<CustomerUserGrantSnapshot> findActiveGrantSnapshot(
            @Param("customerId") long customerId, @Param("userId") long userId,
            @Param("now") Instant now);

    /**
     * 客户行/任务行锁之后的授权当前读与行锁（共用谓词）。
     *
     * <p>MySQL 默认 RR 下，事务早先的普通读会固定快照；等待 customer 锁期间若
     * 撤销已提交，普通 SELECT 仍可能看到旧授权。本查询用当前读（FOR UPDATE）
     * 读取并锁住这位本人的有效授权行，读不到即表示授权已失效。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId"
            + " and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt)")
    Optional<CustomerUserGrantSnapshot> findActiveGrantSnapshotForUpdate(
            @Param("customerId") long customerId, @Param("userId") long userId,
            @Param("now") Instant now);

    /** 任务客户集合按页取本人四项 bool（共用谓词）；权限过滤已在同一事务的查询中完成。 */
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.userId=:userId and cu.customerId in :customerIds"
            + " and cu.disabledAt is null and (cu.revokeAt is null or :now < cu.revokeAt)")
    List<CustomerUserGrantSnapshot> findActiveGrantSnapshots(
            @Param("userId") long userId, @Param("customerIds") Collection<Long> customerIds,
            @Param("now") Instant now);

    /**
     * 到期清理的 keyset 分批读取：revoke_at 非空且已到期（含已人工撤销的行），
     * 按 (revoke_at, id) 升序推进；游标为 null 表示从头开始。
     *
     * <p>每批之外靠游标越过，失败行下一轮绕回重试，不阻塞其后到期行。
     */
    @Query("select cu from CustomerUser cu "
            + "where cu.revokeAt is not null and cu.revokeAt <= :now "
            + "and (:cursorRevokeAt is null or cu.revokeAt > :cursorRevokeAt "
            + "     or (cu.revokeAt = :cursorRevokeAt and cu.id > :cursorId)) "
            + "order by cu.revokeAt asc, cu.id asc")
    List<CustomerUser> findExpiredAfter(@Param("cursorRevokeAt") Instant cursorRevokeAt,
                                        @Param("cursorId") long cursorId,
                                        @Param("now") Instant now, Pageable pageable);

    /**
     * 窄条件删除单条到期关系：原子复核当前事实，防止覆盖并发延期。
     *
     * <p>只看 revoke_at 是否到期，不因 disabled_at 非空而跳过（D-C3）。
     * 返回 0 表示并发期间收回时间被改到未来，调用方跳过该行；
     * 批量删除绕过一级缓存，清空上下文避免脏读。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("delete from CustomerUser cu "
            + "where cu.id=:id and cu.revokeAt is not null and cu.revokeAt <= :now")
    int deleteExpiredById(@Param("id") long id, @Param("now") Instant now);
}
