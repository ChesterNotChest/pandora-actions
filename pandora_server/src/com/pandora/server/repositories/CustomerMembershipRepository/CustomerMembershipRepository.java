package com.pandora.server.repositories.CustomerMembershipRepository;

import com.pandora.server.schema.CustomerMembership;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 客户当前会员关系的数据访问。
 *
 * <p>关系只表达当前事实，没有逻辑删除列；唯一物理删除入口是按客户与会员组合
 * 删除一行，不暴露通用 {@code delete}、按主键删除或批量删除。
 */
public interface CustomerMembershipRepository extends Repository<CustomerMembership, Long> {

    CustomerMembership save(CustomerMembership relation);

    /**
     * 客户行锁之后的当前读：MySQL RR 下普通 SELECT 可能仍停在旧快照，
     * 导致并发新增把已提交的同组合看成不存在。这里用 FOR UPDATE 读取当前行；
     * 仍不捕获唯一键异常做补偿重读。
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<CustomerMembership> findByCustomerIdAndMembershipId(Long customerId,
                                                                 Long membershipId);

    /** 当前关系稳定分页顺序：updatedAt DESC, id DESC。 */
    List<CustomerMembership> findByCustomerIdOrderByUpdatedAtDescIdDesc(Long customerId,
                                                                        Pageable pageable);

    long countByCustomerId(Long customerId);

    /** 唯一允许的物理删除路径：按客户与会员组合移除当前关系。 */
    void deleteByCustomerIdAndMembershipId(Long customerId, Long membershipId);
}
