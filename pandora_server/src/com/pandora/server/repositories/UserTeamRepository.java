package com.pandora.server.repositories;

import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserTeam;
import org.springframework.data.repository.Repository;

import java.util.List;

/**
 * 用户—团队关系表的数据访问。
 *
 * <p><b>⚠️ 这是依赖投影的仓储，不是团队成员模块的仓储。</b>
 * {@code backend--user-department} 的一致性校验需要成员一侧的事实，故这里只提供只读查询。
 * 团队成员模块落地后应替换本类，见 {@code QUESTIONS.md}。
 *
 * <p>只有查询方法：组织模块不维护团队成员关系。
 */
public interface UserTeamRepository extends Repository<UserTeam, Integer> {

    /** 某用户加入的全部团队关系（仍有效）。 */
    List<UserTeam> findByUserIdAndStatus(Integer userId, RecordStatus status);

    /** 某用户是否为指定团队的成员。 */
    boolean existsByUserIdAndTeamIdAndStatus(Integer userId, Integer teamId, RecordStatus status);
}
