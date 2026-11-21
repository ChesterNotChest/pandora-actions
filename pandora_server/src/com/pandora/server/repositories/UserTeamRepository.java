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
public interface UserTeamRepository
        extends Repository<UserTeam, Long>, UserTeamUpsertRepository {

    UserTeam save(UserTeam relation);

    /** 全量读取，仅供内部授权事实变化后的重算使用。 */
    List<UserTeam> findAll();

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

    /**
     * 端点停用或用户失去查看资格时，把该团队的全部有效成员关系置为失效。
     *
     * <p>这是级联失效，不是手动移除：关系行保留，重新关联时由既有 upsert 恢复。
     * 只更新有效行，历史失效行不重写。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update UserTeam ut set ut.disabled = true "
            + "where ut.teamId = :teamId and ut.disabled = false")
    int disableActiveByTeamId(@Param("teamId") Integer teamId);

    /**
     * 部门停用导致其下团队不可见时，按团队所属部门一次性失效成员关系。
     *
     * <p>子查询直接取团队归属，避免调用方先把团队集合读进内存再逐条写。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update UserTeam ut set ut.disabled = true "
            + "where ut.disabled = false and ut.teamId in "
            + "(select t.teamId from Team t where t.deptId = :deptId)")
    int disableActiveByDepartmentId(@Param("deptId") Integer deptId);

    /** 用户失去查看资格时，将其全部有效团队关系置为失效。 */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update UserTeam ut set ut.disabled = true "
            + "where ut.userId = :userId and ut.disabled = false")
    int disableActiveByUserId(@Param("userId") Long userId);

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
     * 该用户全部有效团队关系的团队标识，按标识升序。
     *
     * <p>离职清理在用户锁之后据此取得团队锁；只返回有效关系，历史
     * {@code disabled=true} 行不进入本次删除范围。
     */
    @Query("select ut.teamId from UserTeam ut "
            + "where ut.userId = :userId and ut.disabled = false order by ut.teamId asc")
    List<Integer> findActiveTeamIdsByUserId(@Param("userId") Long userId);

    /**
     * 该用户全部有效团队关系所指向团队的所属部门标识，去重。
     *
     * <p>离职清理按部门标识升序先锁部门，再锁团队；本查询补齐仅由团队成员
     * 关系反推到的部门（不依赖用户—部门关系仍然存在）。
     */
    @Query("select distinct t.deptId from UserTeam ut, Team t "
            + "where ut.teamId = t.teamId and ut.userId = :userId and ut.disabled = false")
    List<Integer> findActiveTeamDepartmentIdsByUserId(@Param("userId") Long userId);

    /**
     * 该用户在给定团队集合中是否有一条有效成员关系。
     *
     * <p>供 {@code TeamMembershipPort} 判断「用户是否为某部门下属团队的有效成员」。
     * 空集合由调用方直接返回 {@code false}，不把空 {@code IN} 交给数据库。
     */
    boolean existsByUserIdAndTeamIdInAndDisabledFalse(Long userId, Collection<Integer> teamIds);

    /**
     * 某团队全部有效成员的用户标识，去重。
     *
     * <p>供组织停用的修正编排停用前收集受影响用户；只读，不参与授权。
     */
    @org.springframework.data.jpa.repository.Query("select distinct ut.userId from UserTeam ut "
            + "where ut.teamId = :teamId and ut.disabled = false")
    java.util.List<Long> findActiveUserIdsByTeamId(@org.springframework.data.repository.query.Param("teamId") Integer teamId);

    /**
     * 某部门下全部团队的有效成员用户标识，去重。
     *
     * <p>供部门停用的修正编排停用前收集受影响用户；只读，不参与授权。
     */
    @org.springframework.data.jpa.repository.Query("select distinct ut.userId from UserTeam ut "
            + "where ut.disabled = false and ut.teamId in "
            + "(select t.teamId from Team t where t.deptId = :deptId)")
    java.util.List<Long> findActiveUserIdsByDepartmentId(@org.springframework.data.repository.query.Param("deptId") Integer deptId);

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
