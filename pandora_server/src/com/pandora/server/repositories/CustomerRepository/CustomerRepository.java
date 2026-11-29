package com.pandora.server.repositories.CustomerRepository;

import com.pandora.server.schema.Customer;
import org.springframework.data.repository.Repository;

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

    boolean existsById(Long id);
}