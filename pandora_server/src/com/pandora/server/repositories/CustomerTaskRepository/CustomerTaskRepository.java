package com.pandora.server.repositories.CustomerTaskRepository;

import com.pandora.server.schema.CustomerTask;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

/**
 * 任务—客户关系的数据访问。
 *
 * <p>解绑只写 {@code disabled_at}；仓储不暴露物理删除。同一对标识至多一行。
 */
public interface CustomerTaskRepository extends Repository<CustomerTask, Long> {

    CustomerTask save(CustomerTask relation);

    Optional<CustomerTask> findById(Long id);

    /** 同一客户与任务的任意状态关系行（含已解绑），重新绑定时复用。 */
    Optional<CustomerTask> findByCustomerIdAndTaskId(Long customerId, Long taskId);

    /**
     * 客户行锁之后的当前读：取得唯一关系行并锁住它。
     *
     * <p>MySQL RR 下，本事务早先的普通读可能已固定旧快照；并发重绑/解绑时，普通
     * SELECT 可能看不到对方刚提交的行，随后插入会撞唯一约束。当前读保证看到最新
     * 已提交关系，并把同一对标识的写入串行化。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select ct from CustomerTask ct where ct.customerId=:customerId and ct.taskId=:taskId")
    Optional<CustomerTask> findByCustomerIdAndTaskIdForUpdate(
            @Param("customerId") long customerId, @Param("taskId") long taskId);

    /** 某客户当前有效的任务关系，按 taskId ASC。 */
    List<CustomerTask> findByCustomerIdAndDisabledAtIsNullOrderByTaskIdAsc(Long customerId);

    /** 某任务当前有效的客户关系，按 customerId ASC。 */
    List<CustomerTask> findByTaskIdAndDisabledAtIsNullOrderByCustomerIdAsc(Long taskId);
}