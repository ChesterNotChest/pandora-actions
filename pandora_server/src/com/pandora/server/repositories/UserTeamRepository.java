package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserTeam;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 用户—团队关系表的数据访问。
 *
 * <p><b>刻意不继承 {@code JpaRepository}</b>：成员关系的物理删除只保留一个按
 * 「用户 id、团队 id」删除有效关系行的窄接口，不暴露按主键、批量或全表删除的通用能力
 * （{@code standard--backend-data-model-common} 的窄例外）。
 *
 * <p>两个方向的集合读取都以关系行标识排序：同一批数据连续两次请求得到同一顺序，
 * 分页遍历不重不漏（{@code standard--api-read-pattern}）。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
public interface UserTeamRepository extends Repository<UserTeam, Long> {

    UserTeam save(UserTeam relation);

    /**
     * 幂等新增或复活一条成员关系。
     *
     * <p>用一条 {@code INSERT ... ON DUPLICATE KEY UPDATE} 完成，而不是「先查再写」：
     * 两个并发请求同时新增同一对标识时，先查后写会让后者撞唯一键并冒成 500，
     * 而规格要求重复提交保持成功幂等。数据库这一层保证「至多一行、重复即成功」。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "insert into user_team (user_id, team_id, disabled) "
            + "values (:userId, :teamId, false) "
            + "on duplicate key update disabled = false", nativeQuery = true)
    int upsert(@Param("userId") Long userId, @Param("teamId") Integer teamId);

    /**
     * 按「用户 id、团队 id」物理删除一条有效成员关系，返回删除影响行数。
     *
     * <p>只删除目标关系行，不删除用户、团队，也不触碰该用户的其它团队归属。
     * 历史 {@code disabled=true} 行不属于有效关系，不在此删除范围内；读取与新增
     * 仍按既有兼容规则处理这些旧行。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("delete from UserTeam ut "
            + "where ut.userId = :userId and ut.teamId = :teamId and ut.disabled = false")
    int deleteActiveByUserIdAndTeamId(@Param("userId") Long userId,
                                      @Param("teamId") Integer teamId);

    /** 同一对标识的任意一行（含历史失效行）。逻辑唯一键保证至多一行。 */
    Optional<UserTeam> findByUserIdAndTeamId(Long userId, Integer teamId);

    /**
     * 按团队读取有效成员关系，只返回团队及其所属部门都仍有效的关系。
     *
     * <p>关系行本身没有状态以外的组织快照；团队/部门被停用后，其关系不应继续
     * 出现在有效组织结构中。分页与计数使用同一条件。
     */
    @Query(value = """
            select ut from UserTeam ut
            where ut.teamId = :teamId and ut.disabled = false
              and ut.teamId in (
                select t.teamId from Team t
                where t.status = :status
                  and t.deptId in (select d.deptId from Department d where d.status = :status))
            order by ut.id asc
            """,
            countQuery = """
            select count(ut) from UserTeam ut
            where ut.teamId = :teamId and ut.disabled = false
              and ut.teamId in (
                select t.teamId from Team t
                where t.status = :status
                  and t.deptId in (select d.deptId from Department d where d.status = :status))
            """)
    Page<UserTeam> findReadableByTeamIdOrderByIdAsc(@Param("teamId") Integer teamId,
                                                    @Param("status") RecordStatus status,
                                                    Pageable pageable);

    /**
     * 按用户读取有效团队归属，只返回仍有效团队及其仍有效部门下的关系。
     */
    @Query(value = """
            select ut from UserTeam ut
            where ut.userId = :userId and ut.disabled = false
              and ut.teamId in (
                select t.teamId from Team t
                where t.status = :status
                  and t.deptId in (select d.deptId from Department d where d.status = :status))
            order by ut.id asc
            """,
            countQuery = """
            select count(ut) from UserTeam ut
            where ut.userId = :userId and ut.disabled = false
              and ut.teamId in (
                select t.teamId from Team t
                where t.status = :status
                  and t.deptId in (select d.deptId from Department d where d.status = :status))
            """)
    Page<UserTeam> findReadableByUserIdOrderByIdAsc(@Param("userId") Long userId,
                                                    @Param("status") RecordStatus status,
                                                    Pageable pageable);

    /**
     * 按用户读取全部有效团队归属，供用户详情的只读投影使用。
     *
     * <p>与分页版本共用同一条活动关系条件；返回值仍按行标识稳定排序，调用方再按
     * 团队标识组织输出，不改变归属事实。
     */
    List<UserTeam> findAllByUserIdAndDisabledFalseOrderByIdAsc(Long userId);

    /**
     * 该用户在给定团队集合中是否有一条有效成员关系。
     *
     * <p>供 {@code TeamMembershipPort} 判断「用户是否为某部门下属团队的有效成员」。
     * 空集合由调用方直接返回 {@code false}，不把空 {@code IN} 交给数据库。
     */
    boolean existsByUserIdAndTeamIdInAndDisabledFalse(Long userId, Collection<Integer> teamIds);

    /**
     * 锁定并回答「该用户是否仍是该部门下某个有效团队的成员」。
     *
     * <p>只更新目标行但不改变值：数据库当前读会看到等待部门锁期间已提交的新增，
     * 避免移除用户—部门关系时依据旧快照放行，留下成员不属于所在部门的状态。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update user_team set disabled = disabled "
            + "where user_id = :userId and disabled = 0 "
            + "and team_id in (select team_id from team "
            + "where dept_id = :deptId and status = 'ENABLED')", nativeQuery = true)
    int lockActiveByUserIdAndDepartmentId(@Param("userId") Long userId,
                                          @Param("deptId") Integer deptId);
}
