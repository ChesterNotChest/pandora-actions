package com.pandora.server.repositories.CustomerUserRepository;

import com.pandora.server.schema.CustomerUser;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;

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

    /** 同一客户与用户的任意状态关系行（含已撤销），重新授权时复用。 */
    Optional<CustomerUser> findByCustomerIdAndUserId(Long customerId, Long userId);

    /** 某客户当前有效的授权人员，按 userId ASC, id ASC。 */
    List<CustomerUser> findByCustomerIdAndDisabledAtIsNullOrderByUserIdAscIdAsc(Long customerId);

    List<CustomerUser> findByCustomerIdAndDisabledAtIsNullOrderByUserIdAscIdAsc(Long customerId,
                                                                                 Pageable pageable);

    long countByCustomerIdAndDisabledAtIsNull(Long customerId);

    /** 某人当前有效的客户授权，按 customerId ASC。 */
    List<CustomerUser> findByUserIdAndDisabledAtIsNullOrderByCustomerIdAsc(Long userId);
}