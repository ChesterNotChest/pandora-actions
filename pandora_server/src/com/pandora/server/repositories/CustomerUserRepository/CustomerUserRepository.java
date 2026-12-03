package com.pandora.server.repositories.CustomerUserRepository;

import com.pandora.server.requests.CustomerUserGrantSnapshot;
import com.pandora.server.schema.CustomerUser;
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
 * 客户—用户授权关系的数据访问。
 *
 * <p>撤销只写 {@code disabled_at}；仓储不暴露物理删除。同一对标识至多一行。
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
     * 读取当前行（含 disabled），让 set/remove 在锁后基于最新事实决定复用、重授或撤销。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select cu from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId")
    Optional<CustomerUser> findByCustomerIdAndUserIdForUpdate(
            @Param("customerId") long customerId, @Param("userId") long userId);

    /** 某客户当前有效的授权人员，按 userId ASC, id ASC。 */
    List<CustomerUser> findByCustomerIdAndDisabledAtIsNullOrderByUserIdAscIdAsc(Long customerId);

    List<CustomerUser> findByCustomerIdAndDisabledAtIsNullOrderByUserIdAscIdAsc(Long customerId,
                                                                                 Pageable pageable);

    long countByCustomerIdAndDisabledAtIsNull(Long customerId);

    /** 某人当前有效的客户授权，按 customerId ASC。 */
    List<CustomerUser> findByUserIdAndDisabledAtIsNullOrderByCustomerIdAsc(Long userId);

    /**
     * 非锁定的标量预检：判断本人是否仍有该客户的有效授权。
     *
     * <p>不把 {@link CustomerUser} 实体载入一级缓存，避免锁后读取复用旧快照。
     * 最终写入前的资格仍以带锁的当前读为准。
     */
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId"
            + " and cu.disabledAt is null")
    Optional<CustomerUserGrantSnapshot> findActiveGrantSnapshot(
            @Param("customerId") long customerId, @Param("userId") long userId);

    /**
     * 客户行/任务行锁之后的授权当前读与行锁。
     *
     * <p>MySQL 默认 RR 下，事务早先的普通读会固定快照；等待 customer 锁期间若
     * 撤销已提交，普通 SELECT 仍可能看到旧授权。本查询用当前读（FOR UPDATE）
     * 读取并锁住这位本人的有效授权行，读不到即表示授权已撤销。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.customerId=:customerId and cu.userId=:userId"
            + " and cu.disabledAt is null")
    Optional<CustomerUserGrantSnapshot> findActiveGrantSnapshotForUpdate(
            @Param("customerId") long customerId, @Param("userId") long userId);

    /** 任务客户集合按页取本人四项 bool；权限过滤已在同一事务的查询中完成。 */
    @Query("select new com.pandora.server.requests.CustomerUserGrantSnapshot("
            + "cu.id, cu.customerId, cu.userId, cu.canViewContact, cu.canViewAddress,"
            + " cu.canViewNotes, cu.canViewMembership) "
            + "from CustomerUser cu where cu.userId=:userId and cu.customerId in :customerIds"
            + " and cu.disabledAt is null")
    List<CustomerUserGrantSnapshot> findActiveGrantSnapshots(
            @Param("userId") long userId, @Param("customerIds") Collection<Long> customerIds);

    /**
     * 某客户当前有效授权名单，一次批量带出 app_user.real_name。
     *
     * <p>返回第 0 项为 {@link CustomerUser}，第 1 项为真实姓名；left join 不按人员
     * 状态过滤，停用用户仍显示姓名，缺失引用时为 null。分页与 count 仍是两次查询，
     * 不逐行读取姓名。
     */
    @Query("select cu, u.realName from CustomerUser cu "
            + "left join User u on u.id=cu.userId "
            + "where cu.customerId=:customerId and cu.disabledAt is null "
            + "order by cu.userId asc, cu.id asc")
    List<Object[]> findActiveRowsByCustomerId(@Param("customerId") long customerId,
                                              Pageable pageable);

    /**
     * set 成功后的单条姓名回填；只读取该客户当前有效关系。
     *
     * <p>返回列表而非 {@code Optional<Object[]>}：Spring Data 对单结果数组的
     * 包装会把两列退化成第一列，列表形式保留 {@code [CustomerUser, name]} 的真实
     * 行形状；调用方取首行，不逐条查询。
     */
    @Query("select cu, u.realName from CustomerUser cu "
            + "left join User u on u.id=cu.userId "
            + "where cu.customerId=:customerId and cu.userId=:userId "
            + "and cu.disabledAt is null")
    List<Object[]> findActiveRowByCustomerIdAndUserId(
            @Param("customerId") long customerId, @Param("userId") long userId);
}
