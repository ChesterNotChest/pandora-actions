package com.pandora.server.repositories;

import org.springframework.data.repository.NoRepositoryBean;
import org.springframework.data.repository.Repository;

import java.util.List;
import java.util.Optional;

/**
 * 数据访问层的公共基底 —— <b>只提供读与写，不提供删除</b>。
 *
 * <p>这是 {@code data-model} 的「所有实体只做逻辑删除」在实现层的落点。
 * 需求方的措辞是「repo 层面不提供实体表的物理删除能力」，措辞很准确：
 *
 * <blockquote>
 * 不是约定大家别删，而是<b>把删除能力从数据访问层拿掉</b>，使误用无从发生。
 * </blockquote>
 *
 * <p>故本接口继承的是 {@link Repository}（一个空标记接口），而<b>不是</b>
 * {@link org.springframework.data.repository.CrudRepository} —— 后者自带
 * {@code delete}、{@code deleteById}、{@code deleteAll}，继承它等于把
 * 「删除」放回数据访问层。停用一律走 {@code setRecordStatus(DISABLED)} 加
 * {@link #save}。
 *
 * <p>它同时也是一个可核验的约束：「数据访问层无物理删除」这条场景，
 * 对应到代码就是<b>本文件里没有 delete 三个字</b>。{@code LogicalRepositoryTest}
 * 据此复核。
 *
 * <p>@param &lt;T&gt;  实体类型
 * @param &lt;ID&gt; 主键类型
 */
@NoRepositoryBean
public interface LogicalRepository<T, ID> extends Repository<T, ID> {

    /** 新增或更新。停用（逻辑删除）也走这里。 */
    <S extends T> S save(S entity);

    <S extends T> List<S> saveAll(Iterable<S> entities);

    Optional<T> findById(ID id);

    List<T> findAll();

    boolean existsById(ID id);

    long count();
}
