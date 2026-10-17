package com.pandora.server.repositories;

import com.pandora.server.schema.UserTeam;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.repository.Repository;

import java.util.Optional;

/**
 * 用户—团队关系表的数据访问。
 *
 * <p><b>刻意不继承 {@code JpaRepository}</b>：移除成员关系是置 {@code disabled}，
 * 数据访问层不提供物理删除能力（{@code standard--backend-data-model-common}）。
 *
 * <p>两个方向的集合读取都以关系行标识排序：同一批数据连续两次请求得到同一顺序，
 * 分页遍历不重不漏（{@code standard--api-read-pattern}）。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
public interface UserTeamRepository extends Repository<UserTeam, Long> {

    UserTeam save(UserTeam relation);

    /** 同一对标识的任意一行（含已失效）。逻辑唯一键保证至多一行。 */
    Optional<UserTeam> findByUserIdAndTeamId(Long userId, Long teamId);

    /** 按团队读取有效成员关系，按行标识稳定排序。 */
    Page<UserTeam> findByTeamIdAndDisabledFalseOrderByIdAsc(Long teamId, Pageable pageable);

    /** 按用户读取有效团队归属，按行标识稳定排序。 */
    Page<UserTeam> findByUserIdAndDisabledFalseOrderByIdAsc(Long userId, Pageable pageable);
}
