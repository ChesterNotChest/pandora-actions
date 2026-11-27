package com.pandora.server.repositories.TeamRepository;

import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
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
 * 团队表的数据访问。
 *
 * <p>与部门同理，只声明需要的方法，不继承带物理删除能力的仓储基类。
 */
public interface TeamRepository extends Repository<Team, Integer> {

    /** 写入或更新一条团队记录。 */
    Team save(Team team);

    Optional<Team> findByTeamId(Integer teamId);

    List<Team> findByDeptIdOrderByTeamIdAsc(Integer deptId);

    /** 按标识读取仍有效的团队。 */
    Optional<Team> findByTeamIdAndStatus(Integer teamId, RecordStatus status);

    /**
     * 只读取所属部门标识，不把团队实体载入持久化上下文。
     *
     * <p>团队修改需要先拿部门 id 去锁部门，再在锁后首次载入团队实体；若锁前先
     * 载入实体，命中 JPA 一级缓存时锁后重读仍会拿到旧负责人。标量预读把这个
     * 旧对象从路径里去掉。
     */
    @Query("select t.deptId from Team t where t.teamId = :teamId and t.status = :status")
    Optional<Integer> findDeptIdByTeamIdAndStatus(@Param("teamId") Integer teamId,
                                                  @Param("status") RecordStatus status);

    /**
     * 标量定位有效团队：标识、所属部门与当前负责人，不把 {@link Team} 实体载入持久化上下文。
     *
     * <p>团队成员新增在取得部门锁之前只能这样探测团队。若锁前先载入实体，等锁期间
     * 负责人被另一事务改任并提交后，锁后的授权重查仍会命中一级缓存里的旧负责人。
     * 该方法与 {@link #findDeptIdByTeamIdAndStatus(Integer, RecordStatus)} 一样，
     * 把“锁前读取”留在实体之外。
     */
    @Query("""
            select t.teamId as teamId, t.deptId as deptId, t.leaderId as leaderId
            from Team t
            where t.teamId = :teamId and t.status = :status
            """)
    Optional<TeamLocation> findLocationByTeamIdAndStatus(@Param("teamId") Integer teamId,
                                                         @Param("status") RecordStatus status);

    /** 有效团队定位投影；字段名与上方查询别名一一对应。 */
    interface TeamLocation {

        Integer getTeamId();

        Integer getDeptId();

        Long getLeaderId();
    }

    /**
     * 集合读取：直接按页取回摘要字段，并带稳定排序键。
     *
     * <p>与部门集合读取同一条规矩：{@link TeamSummary} 由查询构造，不先取回完整实体再裁剪。
     * 排序键 {@code teamName}、{@code teamId} 都在摘要内。
     */
    @Query(value = """
            select new com.pandora.server.requests.TeamSummary(t.teamId, t.teamName, t.deptId, t.leaderId)
            from Team t
            where t.status = :status and t.teamName like concat('%', :name, '%')
            order by t.teamName asc, t.teamId asc
            """,
            countQuery = """
            select count(t)
            from Team t
            where t.status = :status and t.teamName like concat('%', :name, '%')
            """)
    Page<TeamSummary> findSummaries(@Param("status") RecordStatus status,
                                    @Param("name") String name,
                                    Pageable pageable);

    /** 团队数：按团队记录计数，不因成员关系重复计数。 */
    long countByStatus(RecordStatus status);

    /** 某部门下的有效团队 —— 部门删除的级联范围由此确定。 */
    List<Team> findByDeptIdAndStatus(Integer deptId, RecordStatus status);

    /** 按标识批量读取有效团队 —— 供「用户是否仍属某部门下属团队」的校验使用。 */
    List<Team> findByTeamIdInAndStatus(Collection<Integer> teamIds, RecordStatus status);

    /** 某用户是否为某部门下属团队的有效负责人。 */
    boolean existsByLeaderIdAndDeptIdAndStatus(Long leaderId, Integer deptId, RecordStatus status);

    /**
     * 锁定并回答「某用户是否仍负责某部门下的有效团队」。
     *
     * <p>无实际字段变化的 UPDATE 是当前读；用户—部门关系移除在锁住部门后调用，
     * 不会因 MySQL REPEATABLE_READ 的旧快照漏掉刚提交的团队负责人变更。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Team t set t.teamName = t.teamName "
            + "where t.leaderId = :leaderId and t.deptId = :deptId and t.status = :status")
    int lockByLeaderIdAndDeptIdAndStatus(@Param("leaderId") Long leaderId,
                                         @Param("deptId") Integer deptId,
                                         @Param("status") RecordStatus status);

    /** 某用户负责的全部有效团队；同部门归属的一致性校验需要它。 */
    List<Team> findByLeaderIdAndStatus(Long leaderId, RecordStatus status);

    /** 该用户负责的全部团队标识，不论团队是否已停用，按标识升序。 */
    @Query("select t.teamId from Team t where t.leaderId = :leaderId order by t.teamId asc")
    List<Integer> findTeamIdsByLeaderId(@Param("leaderId") Long leaderId);

    /** 给定团队集合的所属部门标识；调用方保证集合非空。 */
    @Query("select distinct t.deptId from Team t where t.teamId in :teamIds")
    List<Integer> findDeptIdsByTeamIdIn(@Param("teamIds") Collection<Integer> teamIds);

    /** 某团队的负责人标识（可能为空或已停用团队）；供修正编排收集受影响用户。 */
    @Query("select t.leaderId from Team t where t.teamId = :teamId and t.leaderId is not null")
    Optional<Long> findLeaderIdByTeamId(@Param("teamId") Integer teamId);

    /** 某部门下全部团队的负责人标识，去重（可能为空集合）；供修正编排收集受影响用户。 */
    @Query("select distinct t.leaderId from Team t where t.deptId = :deptId and t.leaderId is not null")
    List<Long> findLeaderIdsByDeptId(@Param("deptId") Integer deptId);

    /**
     * 按标识对团队行取数据库写锁，不改变字段值。
     *
     * <p>离职级联在锁住相关用户与部门后，按团队标识升序调用。
     */
    @Modifying(flushAutomatically = true)
    @Query("update Team t set t.teamName = t.teamName where t.teamId = :teamId")
    int lockByTeamId(@Param("teamId") Integer teamId);

    /** 清空所有指向该用户的团队负责人引用，返回影响行数。 */
    @Modifying(flushAutomatically = true)
    @Query("update Team t set t.leaderId = null where t.leaderId = :leaderId")
    int clearLeaderByLeaderId(@Param("leaderId") Long leaderId);
}
