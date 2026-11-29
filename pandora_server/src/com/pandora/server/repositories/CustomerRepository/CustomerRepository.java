package com.pandora.server.repositories.CustomerRepository;

import com.pandora.server.schema.Customer;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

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

    boolean existsById(Long id);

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
            + "where cu.customerId=c.id and cu.userId=:visibleUserId and cu.disabledAt is null)) "
            + "order by c.name asc, c.id asc")
    List<Customer> searchPage(@Param("pattern") String pattern,
                              @Param("visibleUserId") Long visibleUserId,
                              Pageable pageable);

    @Query("select count(c) from Customer c where "
            + "(:pattern is null or c.name like :pattern escape '!') and "
            + "(:visibleUserId is null or exists (select cu.id from CustomerUser cu "
            + "where cu.customerId=c.id and cu.userId=:visibleUserId and cu.disabledAt is null))")
    long countSearch(@Param("pattern") String pattern,
                     @Param("visibleUserId") Long visibleUserId);
}