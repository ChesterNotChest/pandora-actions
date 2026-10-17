package com.pandora.server.repositories;

import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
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

    /** 按标识读取仍有效的团队。 */
    Optional<Team> findByTeamIdAndStatus(Integer teamId, RecordStatus status);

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
    boolean existsByLeaderIdAndDeptIdAndStatus(Integer leaderId, Integer deptId, RecordStatus status);

    /** 某用户负责的全部有效团队；同部门归属的一致性校验需要它。 */
    List<Team> findByLeaderIdAndStatus(Integer leaderId, RecordStatus status);
}
