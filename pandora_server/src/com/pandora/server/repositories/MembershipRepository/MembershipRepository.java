package com.pandora.server.repositories.MembershipRepository;

import com.pandora.server.schema.Membership;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

/** 会员定义的数据访问；不提供物理删除。 */
public interface MembershipRepository extends Repository<Membership, Long> {

    Membership save(Membership membership);

    Optional<Membership> findById(Long id);

    /** 会员定义的稳定顺序：id ASC。 */
    List<Membership> findAllByOrderByIdAsc();

    List<Membership> findAllByOrderByIdAsc(Pageable pageable);

    /** 定义维护先锁定义行，避免并发 PATCH 用旧快照覆盖。 */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select m from Membership m where m.id=:id")
    Optional<Membership> lockById(@Param("id") long id);

    long count();

    /** 客户会员投影按关系批量取定义，不逐条查询。 */
    List<Membership> findAllById(Iterable<Long> ids);
}