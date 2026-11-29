package com.pandora.server.repositories.CustomerMembershipRepository;

import com.pandora.server.schema.CustomerMembership;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 客户会员签约记录的数据访问。
 *
 * <p>记录是历史事实，没有逻辑删除列，也不提供物理删除；同一客户允许多条。
 */
public interface CustomerMembershipRepository extends Repository<CustomerMembership, Long> {

    CustomerMembership save(CustomerMembership relation);

    Optional<CustomerMembership> findById(Long id);

    /** 客户会员投影的稳定分页顺序：startsOn DESC, id DESC。 */
    List<CustomerMembership> findByCustomerIdOrderByStartsOnDescIdDesc(Long customerId);

    List<CustomerMembership> findByCustomerIdOrderByStartsOnDescIdDesc(Long customerId,
                                                                        Pageable pageable);

    Optional<CustomerMembership> findByIdAndCustomerId(Long id, Long customerId);

    long countByCustomerId(Long customerId);

    boolean existsByCustomerIdAndMembershipId(Long customerId, Long membershipId);
}