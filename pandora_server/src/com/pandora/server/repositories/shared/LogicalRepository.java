package com.pandora.server.repositories.shared;

import com.pandora.server.schema.AccountStatus;
import org.springframework.data.repository.NoRepositoryBean;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 全系统仓储的基类：<b>只有读写，没有删除</b>。
 *
 * <p>刻意继承 Spring Data 的 {@link Repository} 标记接口，而<b>不是</b>
 * {@code CrudRepository} —— 后者自带 {@code delete*} 一组方法。继承它，
 * 「删除」就等于一行代码；不继承，数据访问层里根本没有物理删除可调，
 * 逻辑删除成了唯一可行的路径。这条约束靠类型系统保证，不靠约定。
 *
 * <p>删除一律以 {@link AccountStatus#DISABLED} 表达，记录留在表里。
 *
 * @param <T>  实体类型
 * @param <ID> 主键类型
 */
@NoRepositoryBean
public interface LogicalRepository<T, ID> extends Repository<T, ID> {

    /** 保存新增或更新，返回持久化后的实体。 */
    <S extends T> S save(S entity);

    /** 按主键查询。 */
    Optional<T> findById(ID id);

    /** 按主键判断存在性。 */
    boolean existsById(ID id);

    /** 查询全部；无分页需求的小表用。 */
    List<T> findAll();

    /** 计数。 */
    long count();
}
