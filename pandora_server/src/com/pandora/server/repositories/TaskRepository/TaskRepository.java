package com.pandora.server.repositories.TaskRepository;

import com.pandora.server.services.TaskModule.TaskPermission;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;

import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.requests.TaskArchiveSnapshot;
import com.pandora.server.requests.TaskSearchPerson;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.User;

/**
 * 任务表的数据访问。
 *
 * <p>本仓储承担两条不可绕开的边界：
 * <ul>
 *   <li><b>归档派生</b>：普通 getter 一律要求任务所属部门仍为 {@code ENABLED}；
 *       管理员归档 getter 只返回所属部门为 {@code DISABLED} 的任务，二者互斥。</li>
 *   <li><b>可见范围先于分页</b>：查看锚点、状态、关键词、日期、目标人员、我的任务
 *       与创建人/负责人筛选都写进同一条 JPQL，{@code countQuery} 复用同一谓词。</li>
 * </ul>
 *
 * <p>刻意不继承 {@code JpaRepository}：它自带的物理删除能力不符合数据模型合同。
 */
public interface TaskRepository extends Repository<Task, Long>, ArchiveTaskPeopleSearch {

    String ORDER_KEYS = "CASE WHEN t.status = :firstStatus THEN 0 ELSE 1 END ASC, "
            + "t.effectiveEndTime ASC, "
            + "t.createdTime DESC, "
            + "t.id ASC";

    String ORDER_BY = "ORDER BY " + ORDER_KEYS;



    String ACTIVE_DEPARTMENT = " AND EXISTS (SELECT d FROM Department d "
            + "WHERE d.deptId = t.departmentId "
            + "AND d.status = com.pandora.server.schema.RecordStatus.ENABLED)";

    String ARCHIVED_DEPARTMENT = " AND EXISTS (SELECT d FROM Department d "
            + "WHERE d.deptId = t.departmentId "
            + "AND d.status = com.pandora.server.schema.RecordStatus.DISABLED)";

    /** 归档集合的可选部门节点收窄；必须与取页、count 共用同一条件。 */
    String ARCHIVE_DEPARTMENT_FILTER = " AND (:departmentId IS NULL OR t.departmentId = :departmentId)";

    String FILTER = " FROM Task t WHERE t.status IN :statuses" + ACTIVE_DEPARTMENT;

    String KEYWORD_FILTER = " AND (:keyword IS NULL"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.name)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(t.detail)) > 0"
            + " OR EXISTS (SELECT tu.id FROM TaskUser tu, User u"
            + " WHERE tu.taskId = t.id AND tu.disabled = false AND u.id = tu.userId"
            + " AND u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND (LOCATE(LOWER(:keyword), LOWER(u.realName)) > 0"
            + " OR LOCATE(LOWER(:keyword), LOWER(u.username)) > 0"
            + " OR (:searchPeople = true AND u.id IN :searchUserIds))))";

    String ALL_DAY_RANGE_FILTER = " AND (:rangeStart IS NULL"
            + " OR (t.allDay = false AND t.startTime <= :rangeEnd AND t.endTime >= :rangeStart)"
            + " OR (t.allDay = true AND t.startTime < :rangeDayEndExclusive"
            + " AND t.endTime >= :rangeDayStart))";

    String VISIBILITY_FILTER = " AND (:viewAll = true OR ("
            + "(:viewOwnerOnly = true AND t.responsibleUserId = :actorId"
            + " AND (:viewDepartmentId = -1 OR t.departmentId = :viewDepartmentId))"
            + " OR (:viewSelfAny = true AND (t.responsibleUserId = :actorId"
            + " OR EXISTS (SELECT tuAny.id FROM TaskUser tuAny"
            + " WHERE tuAny.taskId = t.id AND tuAny.userId = :actorId AND tuAny.disabled = false)))"
            + " OR (:viewOwnerOnly = false AND :viewSelfAny = false"
            + " AND t.departmentId = :viewDepartmentId AND ("
            + ":viewDepartment = true"
            + " OR t.responsibleUserId = :actorId"
            + " OR EXISTS (SELECT tuSelf.id FROM TaskUser tuSelf"
            + " WHERE tuSelf.taskId = t.id AND tuSelf.userId = :actorId AND tuSelf.disabled = false)"
            + " OR (:viewTeam = true AND ("
            + "t.responsibleUserId IN :teamMemberIds"
            + " OR EXISTS (SELECT tuTeam.id FROM TaskUser tuTeam"
            + " WHERE tuTeam.taskId = t.id AND tuTeam.userId IN :teamMemberIds"
            + " AND tuTeam.disabled = false)))"
            + "))))";

    String ASSOCIATED_ONLY_FILTER = " AND (:associatedOnly = false"
            + " OR EXISTS (SELECT tuOnly.id FROM TaskUser tuOnly"
            + " WHERE tuOnly.taskId = t.id AND tuOnly.userId = :actorId"
            + " AND tuOnly.disabled = false))";

    /** 我的任务 = 当前负责人，或当前有效关联；历史创建人不入选。 */
    String MINE_ONLY_FILTER = " AND (:mineOnly = false"
            + " OR t.responsibleUserId = :actorId"
            + " OR EXISTS (SELECT tuMine.id FROM TaskUser tuMine"
            + " WHERE tuMine.taskId = t.id AND tuMine.userId = :actorId"
            + " AND tuMine.disabled = false))";

    /**
     * 目标人员有效关联的 SQL 形状：仍以未失效 {@code task_user} 行为入口，再用
     * {@link com.pandora.server.services.TaskModule.TaskPermission} 从统一组织事实算出的范围参数
     * 判断目标当前是否属于任务部门或位于部门之上。SQL 不复制组织树，不读取 rank，
     * 也不映射第二份 User/app_user 实体。
     */
    String TARGET_ASSOCIATION_FILTER = "(:targetAffiliationValid = true"
            + " AND EXISTS (SELECT tuTarget.id FROM TaskUser tuTarget"
            + " WHERE tuTarget.taskId = t.id AND tuTarget.userId = :targetUserId"
            + " AND tuTarget.disabled = false)"
            + " AND (:targetAboveDepartment = true"
            + " OR t.departmentId = :targetDepartmentId))";

    String TARGET_USER_FILTER = " AND (:targetUserId IS NULL"
            + " OR " + TARGET_ASSOCIATION_FILTER + ")";

    String IDENTITY_FILTERS = " AND (:creatorFilter IS NULL OR t.creatorId = :creatorFilter)"
            + " AND (:responsibleFilter IS NULL OR t.responsibleUserId = :responsibleFilter)";

    String FILTERED = KEYWORD_FILTER + ALL_DAY_RANGE_FILTER + VISIBILITY_FILTER
            + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + TARGET_USER_FILTER + IDENTITY_FILTERS;

    String LIST_SELECT = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime,"
            + " t.allDay, t.departmentId, t.responsibleUserId) ";

    String COUNT_SELECT = "SELECT COUNT(t) ";

    Task save(Task task);

    /** 普通读取：所属部门已删除的任务不可见。 */
    @Query("SELECT t FROM Task t WHERE t.id = :id" + ACTIVE_DEPARTMENT)
    Optional<Task> findById(@Param("id") Long id);

    @Query("SELECT t FROM Task t WHERE t.id IN :ids" + ACTIVE_DEPARTMENT)
    List<Task> findActiveByIdInChunk(@Param("ids") Collection<Long> ids);

    /** 按任务标识集合批量读取未归档任务；每 500 个标识一条集合查询。 */
    default List<Task> findActiveByIdIn(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(ids));
        List<Task> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findActiveByIdInChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size()))));
        }
        return result;
    }

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM Task t WHERE t.id = :id" + ACTIVE_DEPARTMENT)
    Optional<Task> findByIdForUpdate(@Param("id") Long id);

    /**
     * 当前仍归这些人员负责的未归档任务标识；D8 修正编排据此定位需要先做负责人顺延的任务，
     * 只读定位，不参与授权，也不复制顺延规则。
     */
    @Query("SELECT t.id FROM Task t WHERE t.responsibleUserId IN :userIds" + ACTIVE_DEPARTMENT)
    List<Long> findActiveIdsByResponsibleUserIdIn(@Param("userIds") Collection<Long> userIds);

    /**
     * 无锁读取关联写入所需的最小任务事实，不把 {@link Task} 实体载入一级缓存。
     *
     * <p>关联替换在锁用户之前做权限/状态预检；若这里返回实体，等用户锁期间任务
     * 被关闭后，锁后的 {@code findByIdAndDisabledFalseForUpdate} 会复用旧实体。
     */
    @Query("SELECT new com.pandora.server.requests.TaskAccessSnapshot("
            + "t.id, t.creatorId, t.departmentId, t.responsibleUserId, t.status) "
            + "FROM Task t WHERE t.id = :id" + ACTIVE_DEPARTMENT)
    Optional<TaskAccessSnapshot> findAccessSnapshotById(@Param("id") Long id);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT new com.pandora.server.requests.TaskAccessSnapshot("
            + "t.id, t.creatorId, t.departmentId, t.responsibleUserId, t.status) "
            + "FROM Task t WHERE t.id = :id" + ACTIVE_DEPARTMENT)
    Optional<TaskAccessSnapshot> findAccessSnapshotByIdForUpdate(@Param("id") Long id);

    /**
     * 管理员归档单项读取，只返回只读投影；调用方必须先完成真实管理员身份校验。
     */
    @Query("SELECT new com.pandora.server.requests.TaskArchiveSnapshot("
            + "t.id, t.name, t.detail, t.status, t.creatorId, t.departmentId,"
            + " t.responsibleUserId, t.startTime, t.endTime, t.completedTime, t.createdTime, t.allDay) "
            + "FROM Task t WHERE t.id = :id" + ARCHIVED_DEPARTMENT)
    Optional<com.pandora.server.requests.TaskArchiveSnapshot> findArchivedSnapshotById(
            @Param("id") Long id);

    @Query("SELECT COUNT(t) FROM Task t WHERE 1 = 1" + ARCHIVED_DEPARTMENT)
    long countArchived();

    /** 管理员归档历史列表；任务字段只经归档投影返回。 */
    @Query(value = "SELECT new com.pandora.server.requests.TaskArchiveSnapshot("
            + "t.id, t.name, t.detail, t.status, t.creatorId, t.departmentId,"
            + " t.responsibleUserId, t.startTime, t.endTime, t.completedTime, t.createdTime, t.allDay) "
            + "FROM Task t WHERE (t.name LIKE :pattern ESCAPE '!' OR CAST(t.id AS string) = :keyword)"
            + ARCHIVED_DEPARTMENT + " ORDER BY t.id DESC",
            countQuery = "SELECT COUNT(t) FROM Task t WHERE "
            + "(t.name LIKE :pattern ESCAPE '!' OR CAST(t.id AS string) = :keyword)"
            + ARCHIVED_DEPARTMENT)
    Page<com.pandora.server.requests.TaskArchiveSnapshot> findArchivedSnapshots(
            @Param("pattern") String pattern, @Param("keyword") String keyword, Pageable pageable);

    /**
     * 普通集合读取：查看锚点与全部业务过滤同一条 JPQL，分页与 total 同源。
     */
    @Query(value = LIST_SELECT + FILTER + FILTERED + " " + TaskPinRepository.PERSONAL_ORDER_BY,
            countQuery = COUNT_SELECT + FILTER + FILTERED)
    Page<TaskListRow> findSummaryRowsFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("searchPeople") boolean searchPeople,
            @Param("searchUserIds") Collection<Long> searchUserIds,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("viewAll") boolean viewAll,
            @Param("viewDepartment") boolean viewDepartment,
            @Param("viewTeam") boolean viewTeam,
            @Param("viewOwnerOnly") boolean viewOwnerOnly,
            @Param("viewSelfAny") boolean viewSelfAny,
            @Param("viewDepartmentId") Integer viewDepartmentId,
            @Param("teamMemberIds") Collection<Long> teamMemberIds,
            @Param("actorId") Long actorId,
            @Param("associatedOnly") boolean associatedOnly,
            @Param("mineOnly") boolean mineOnly,
            @Param("targetUserId") Long targetUserId,
            @Param("targetAffiliationValid") boolean targetAffiliationValid,
            @Param("targetAboveDepartment") boolean targetAboveDepartment,
            @Param("targetDepartmentId") Integer targetDepartmentId,
            @Param("creatorFilter") Long creatorFilter,
            @Param("responsibleFilter") Long responsibleFilter,
            @Param("personalOrder") boolean personalOrder,
            @Param("pinActorId") Long pinActorId,
            Pageable pageable);

    /** 本人有效关联的普通任务：当前查看谓词先于 count/order/limit。 */
    @Query(value = LIST_SELECT + " FROM Task t WHERE t.status IN :statuses" + ACTIVE_DEPARTMENT
            + VISIBILITY_FILTER
            + " AND EXISTS (SELECT tuOwn.id FROM TaskUser tuOwn WHERE tuOwn.taskId = t.id"
            + " AND tuOwn.userId = :actorId AND tuOwn.disabled = false) "
            + ORDER_BY,
            countQuery = COUNT_SELECT + " FROM Task t WHERE t.status IN :statuses" + ACTIVE_DEPARTMENT
                    + VISIBILITY_FILTER
                    + " AND EXISTS (SELECT tuOwnCount.id FROM TaskUser tuOwnCount"
                    + " WHERE tuOwnCount.taskId = t.id AND tuOwnCount.userId = :actorId"
                    + " AND tuOwnCount.disabled = false)")
    Page<TaskListRow> findAssignedRowsFiltered(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("viewAll") boolean viewAll,
            @Param("viewDepartment") boolean viewDepartment,
            @Param("viewTeam") boolean viewTeam,
            @Param("viewOwnerOnly") boolean viewOwnerOnly,
            @Param("viewSelfAny") boolean viewSelfAny,
            @Param("viewDepartmentId") Integer viewDepartmentId,
            @Param("teamMemberIds") Collection<Long> teamMemberIds,
            @Param("actorId") Long actorId,
            Pageable pageable);

    /** 首页关联任务的当前查看谓词 + 截止时间排序；limit 在过滤、排序之后。 */
    @Query("SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime,"
            + " t.allDay, t.departmentId, t.responsibleUserId) "
            + "FROM Task t WHERE t.status = com.pandora.server.schema.TaskStatus.IN_PROGRESS"
            + ACTIVE_DEPARTMENT + VISIBILITY_FILTER
            + " AND EXISTS (SELECT tuUp.id FROM TaskUser tuUp WHERE tuUp.taskId = t.id"
            + " AND tuUp.userId = :actorId AND tuUp.disabled = false)"
            + " AND t.effectiveEndTime >= :from"
            + " ORDER BY t.effectiveEndTime ASC, t.id ASC")
    List<TaskListRow> findUpcomingAssignedRowsFiltered(
            @Param("viewAll") boolean viewAll,
            @Param("viewDepartment") boolean viewDepartment,
            @Param("viewTeam") boolean viewTeam,
            @Param("viewOwnerOnly") boolean viewOwnerOnly,
            @Param("viewSelfAny") boolean viewSelfAny,
            @Param("viewDepartmentId") Integer viewDepartmentId,
            @Param("teamMemberIds") Collection<Long> teamMemberIds,
            @Param("actorId") Long actorId,
            @Param("from") Instant from,
            Pageable pageable);

    /** 管理员历史目录的普通任务投影；只排除归档，不套普通用户查看范围。 */
    @Query(value = LIST_SELECT + " FROM Task t WHERE"
            + " (:keyword IS NULL OR LOCATE(LOWER(:keyword), LOWER(t.name)) > 0"
            + " OR CAST(t.id AS string) = :keyword)" + ACTIVE_DEPARTMENT + " ORDER BY t.id DESC",
            countQuery = "SELECT COUNT(t) FROM Task t WHERE"
                    + " (:keyword IS NULL OR LOCATE(LOWER(:keyword), LOWER(t.name)) > 0"
                    + " OR CAST(t.id AS string) = :keyword)" + ACTIVE_DEPARTMENT)
    Page<TaskListRow> findHistoryTaskRows(@Param("keyword") String keyword, Pageable pageable);

    /** 管理员归档集合读取：只含所属部门已删除的任务；可选部门在关键词、排序和分页之前收窄。 */
    @Query(value = LIST_SELECT + " FROM Task t WHERE t.status IN :statuses" + ARCHIVED_DEPARTMENT
            + ARCHIVE_DEPARTMENT_FILTER
            + KEYWORD_FILTER + ALL_DAY_RANGE_FILTER + IDENTITY_FILTERS + " " + ORDER_BY,
            countQuery = COUNT_SELECT + " FROM Task t WHERE t.status IN :statuses"
                    + ARCHIVED_DEPARTMENT + ARCHIVE_DEPARTMENT_FILTER
                    + KEYWORD_FILTER + ALL_DAY_RANGE_FILTER + IDENTITY_FILTERS)
    Page<TaskListRow> findArchivedSummaryRows(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("searchPeople") boolean searchPeople,
            @Param("searchUserIds") Collection<Long> searchUserIds,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("departmentId") Integer departmentId,
            @Param("creatorFilter") Long creatorFilter,
            @Param("responsibleFilter") Long responsibleFilter,
            Pageable pageable);

    /**
     * 只取启用且仍有有效任务关联的人员最小投影，禁止作为 API 响应。
     */
    @Query("SELECT DISTINCT new com.pandora.server.requests.TaskSearchPerson("
            + "u.id, u.realName, u.username, u.phone) FROM User u"
            + " WHERE u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND EXISTS (SELECT tu.id FROM TaskUser tu, Task t"
            + " WHERE tu.userId = u.id AND tu.disabled = false AND tu.taskId = t.id"
            + " AND EXISTS (SELECT d FROM Department d WHERE d.deptId = t.departmentId"
            + " AND d.status = com.pandora.server.schema.RecordStatus.ENABLED))")
    List<com.pandora.server.requests.TaskSearchPerson> findSearchPeople();

    /** 通知审核收件人重算的候选任务；逐条用当前审核人解析过滤，不在仓储复制审核树。 */
    @Query("SELECT t FROM Task t WHERE t.status IN :statuses" + ACTIVE_DEPARTMENT
            + " ORDER BY t.id ASC")
    List<Task> findReviewCandidates(@Param("statuses") Collection<TaskStatus> statuses);

    @Query("SELECT COUNT(t) FROM Task t WHERE t.status = :status"
            + ACTIVE_DEPARTMENT + " AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusInWindow(@Param("status") TaskStatus status,
                               @Param("from") Instant from,
                               @Param("to") Instant to);

    @Query("SELECT COUNT(t) FROM Task t WHERE t.status IN :statuses"
            + ACTIVE_DEPARTMENT + " AND t.endTime >= :from AND t.endTime < :to")
    long countByStatusesInWindow(@Param("statuses") Collection<TaskStatus> statuses,
                                 @Param("from") Instant from,
                                 @Param("to") Instant to);

    @Query("SELECT COUNT(t) FROM Task t WHERE t.status IN :statuses"
            + ACTIVE_DEPARTMENT
            + " AND t.endTime >= :from AND t.endTime < :to "
            + "AND " + TARGET_ASSOCIATION_FILTER + " "
            + VISIBILITY_FILTER)
    long countTargetTasksInWindow(@Param("statuses") Collection<TaskStatus> statuses,
                                  @Param("targetUserId") Long targetUserId,
                                  @Param("targetAffiliationValid") boolean targetAffiliationValid,
                                  @Param("targetAboveDepartment") boolean targetAboveDepartment,
                                  @Param("targetDepartmentId") Integer targetDepartmentId,
                                  @Param("from") Instant from,
                                  @Param("to") Instant to,
                                  @Param("viewAll") boolean viewAll,
                                  @Param("viewDepartment") boolean viewDepartment,
                                  @Param("viewTeam") boolean viewTeam,
                                  @Param("viewOwnerOnly") boolean viewOwnerOnly,
                                  @Param("viewSelfAny") boolean viewSelfAny,
                                  @Param("viewDepartmentId") Integer viewDepartmentId,
                                  @Param("teamMemberIds") Collection<Long> teamMemberIds,
                                  @Param("actorId") Long actorId);

    /**
     * 条件状态转换；附加归档部门排除，避免归档后仍用旧实体写入。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE Task t SET t.status = :target, t.completedTime = :completedTime "
            + "WHERE t.id = :id AND t.status = :expected" + ACTIVE_DEPARTMENT)
    int updateStatusIfCurrent(@Param("id") Long id,
                              @Param("expected") TaskStatus expected,
                              @Param("target") TaskStatus target,
                              @Param("completedTime") Instant completedTime);

    /**
     * 系统顺延的唯一负责人写入：只在当前负责人仍是期望值、任务未完成且未归档时生效。
     * 返回 0 表示并发已改变或不应顺延，调用方整体回滚/重读。
     */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE Task t SET t.responsibleUserId = :target "
            + "WHERE t.id = :id AND t.responsibleUserId = :expected"
            + " AND t.status <> com.pandora.server.schema.TaskStatus.CLOSED"
            + ACTIVE_DEPARTMENT)
    int updateResponsibleIfCurrent(@Param("id") Long id,
                                   @Param("expected") Long expected,
                                   @Param("target") Long target);
}

/**
 * 归档人员搜索的只读投影查询。
 *
 * <p>它由 {@link TaskRepository} 继承，因而仍属于同一任务仓储文件；查询只以
 * {@code task_user} 的归档关系为入口，不读取普通 getter 的活动部门前置条件，
 * 也不映射第二个 User/app_user 实体或新的归档字段。
 */
interface ArchiveTaskPeopleSearch {

    @Query("SELECT DISTINCT new com.pandora.server.requests.TaskSearchPerson("
            + "u.id, u.realName, u.username, u.phone) FROM User u"
            + " WHERE u.status = com.pandora.server.schema.AccountStatus.ENABLED"
            + " AND EXISTS (SELECT tu.id FROM TaskUser tu, Task t"
            + " WHERE tu.userId = u.id AND tu.disabled = false AND tu.taskId = t.id"
            + TaskRepository.ARCHIVED_DEPARTMENT + ")")
    List<com.pandora.server.requests.TaskSearchPerson> findArchivedSearchPeople();
}
