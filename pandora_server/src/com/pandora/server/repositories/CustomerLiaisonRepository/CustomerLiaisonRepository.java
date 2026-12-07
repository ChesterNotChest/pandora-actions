package com.pandora.server.repositories.CustomerLiaisonRepository;

import com.pandora.server.schema.Liaison;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.List;

/**
 * 客户对接记录的只读数据访问。
 *
 * <p>刻意继承 {@link Repository} 而不是 {@code JpaRepository}：本轮没有写入、
 * 修改或删除能力，仓储只暴露按客户计数和带作者姓名的稳定分页查询。作者姓名为
 * 一次 {@code left join User} 投影；不按作者状态过滤，作者离职后历史记录仍可读。
 */
public interface CustomerLiaisonRepository extends Repository<Liaison, Long> {

    long countByCustomerId(Long customerId);

    /**
     * 稳定分页顺序：liaisonAt DESC, id DESC；同一毫秒由 id 兜底。
     * 一次 join 返回当前作者姓名，同页多条记录不逐条查询用户。
     */
    @Query("select l, u.realName from Liaison l "
            + "left join User u on u.id=l.authorUserId "
            + "where l.customerId=:customerId "
            + "order by l.liaisonAt desc, l.id desc")
    List<Object[]> findPageWithAuthorName(@Param("customerId") long customerId,
                                          Pageable pageable);
}
