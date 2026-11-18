package com.pandora.server.repositories;

import com.pandora.server.schema.TaskPin;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.requests.TaskListRow;
import org.springframework.data.repository.Repository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import java.util.*;
import java.time.Instant;
import static com.pandora.server.repositories.TaskRepository.*;

public interface TaskPinRepository extends Repository<TaskPin, Long> {
    TaskPin save(TaskPin pin);
    Optional<TaskPin> findByUserIdAndTaskId(Long userId, Long taskId);
    List<TaskPin> findByUserIdAndTaskIdInAndDisabledFalse(Long userId, Collection<Long> taskIds);

    String PIN_ORDER_BY = "ORDER BY CASE WHEN EXISTS (SELECT p.id FROM TaskPin p "
            + "WHERE p.userId = :actorId AND p.taskId = t.id AND p.disabled = false) "
            + "THEN 0 ELSE 1 END ASC, " + ORDER_KEYS;

    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + KEYWORD_ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + PIN_ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + KEYWORD_ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER)
    Page<TaskListRow> findSummaryRowsFilteredPinned(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("associatedOnly") boolean associatedOnly,
            @Param("mineOnly") boolean mineOnly,
            @Param("actorId") Long actorId,
            Pageable pageable);

    @Query(value = "SELECT new com.pandora.server.requests.TaskListRow("
            + "t.id, t.name, t.status, t.creatorId, t.startTime, t.endTime, t.createdTime, t.allDay) " + FILTER
            + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
            + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
            + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
            + "AND tu.disabled = false)) "
            + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER + PIN_ORDER_BY,
            countQuery = "SELECT COUNT(t) " + FILTER + EXPANDED_KEYWORD_FILTER + ALL_DAY_RANGE_FILTER
                    + " AND (:unrestricted = true OR t.creatorId IN :creatorIds OR t.id IN "
                    + "(SELECT tu.taskId FROM TaskUser tu WHERE tu.userId IN :associatedUserIds "
                    + "AND tu.disabled = false)) "
                    + ASSOCIATED_ONLY_FILTER + MINE_ONLY_FILTER)
    Page<TaskListRow> findSummaryRowsWithPeopleFilteredPinned(
            @Param("statuses") Collection<TaskStatus> statuses,
            @Param("firstStatus") TaskStatus firstStatus,
            @Param("keyword") String keyword,
            @Param("searchUserIds") Collection<Long> searchUserIds,
            @Param("rangeStart") Instant rangeStart,
            @Param("rangeEnd") Instant rangeEnd,
            @Param("rangeDayStart") Instant rangeDayStart,
            @Param("rangeDayEndExclusive") Instant rangeDayEndExclusive,
            @Param("unrestricted") boolean unrestricted,
            @Param("creatorIds") Collection<Long> creatorIds,
            @Param("associatedUserIds") Collection<Long> associatedUserIds,
            @Param("associatedOnly") boolean associatedOnly,
            @Param("mineOnly") boolean mineOnly,
            @Param("actorId") Long actorId,
            Pageable pageable);
}
