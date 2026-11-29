package com.pandora.server.repositories.MembershipRepository;

import com.pandora.server.schema.Membership;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

/** 会员定义的数据访问；不提供物理删除。 */
public interface MembershipRepository extends Repository<Membership, Long> {

    Membership save(Membership membership);

    Optional<Membership> findById(Long id);

    /** 会员目录的稳定顺序：id ASC。 */
    List<Membership> findAllByOrderByIdAsc();
}