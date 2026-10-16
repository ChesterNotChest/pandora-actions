package com.pandora.server.repositories;

import com.pandora.server.schema.AppUser;
import com.pandora.server.schema.RecordStatus;
import org.springframework.data.repository.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 用户表的数据访问。
 *
 * <p><b>⚠️ 这是依赖投影的仓储，不是用户模块的仓储。</b>只提供组织模块需要的只读事实：
 * 用户是否存在、职位是什么、姓名如何。用户模块落地后应替换本类，见 {@code QUESTIONS.md}。
 *
 * <p>只有查询方法，没有保存或删除：组织模块不修改用户记录。
 */
public interface AppUserRepository extends Repository<AppUser, Integer> {

    /** 按标识读取仍有效的用户。 */
    Optional<AppUser> findByUserIdAndStatus(Integer userId, RecordStatus status);

    /** 批量读取仍有效的用户，用于把负责人姓名一次取回。 */
    List<AppUser> findByUserIdInAndStatus(Collection<Integer> userIds, RecordStatus status);
}
