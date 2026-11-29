package com.pandora.server.repositories.CustomerTaskRepository;

import com.pandora.server.schema.CustomerTask;
import org.springframework.data.repository.Repository;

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

    /** 某客户当前有效的任务关系，按 taskId ASC。 */
    List<CustomerTask> findByCustomerIdAndDisabledAtIsNullOrderByTaskIdAsc(Long customerId);

    /** 某任务当前有效的客户关系，按 customerId ASC。 */
    List<CustomerTask> findByTaskIdAndDisabledAtIsNullOrderByCustomerIdAsc(Long taskId);
}