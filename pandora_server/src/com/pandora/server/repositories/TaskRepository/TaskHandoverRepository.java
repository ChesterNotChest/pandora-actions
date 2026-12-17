package com.pandora.server.repositories.TaskRepository;

import com.pandora.server.schema.TaskHandoverRequest;
import jakarta.persistence.LockModeType;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

public interface TaskHandoverRepository extends Repository<TaskHandoverRequest, Long> {
    TaskHandoverRequest save(TaskHandoverRequest request);
    Optional<TaskHandoverRequest> findByApplicantIdAndIdempotencyKey(Long applicantId, String idempotencyKey);
    Optional<TaskHandoverRequest> findByTaskIdAndId(Long taskId, Long id);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select h from TaskHandoverRequest h where h.taskId = :taskId and h.status = :status")
    Optional<TaskHandoverRequest> lockByTaskIdAndStatus(@Param("taskId") long taskId, @Param("status") TaskHandoverRequest.Status status);
    default Optional<TaskHandoverRequest> lockPendingByTaskId(long taskId) { return lockByTaskIdAndStatus(taskId, TaskHandoverRequest.Status.PENDING); }
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select h from TaskHandoverRequest h where h.taskId = :taskId and h.id = :id")
    Optional<TaskHandoverRequest> lockByTaskIdAndId(@Param("taskId") long taskId, @Param("id") long id);
    Optional<TaskHandoverRequest> findByTaskIdAndStatus(Long taskId, TaskHandoverRequest.Status status);

    @Query("select h from TaskHandoverRequest h where h.taskId in :taskIds and h.status = :status")
    List<TaskHandoverRequest> findByTaskIdInAndStatusChunk(@Param("taskIds") Collection<Long> taskIds,
                                                           @Param("status") TaskHandoverRequest.Status status);

    default List<TaskHandoverRequest> findByTaskIdInAndStatus(Collection<Long> taskIds,
                                                              TaskHandoverRequest.Status status) {
        if (taskIds == null || taskIds.isEmpty()) return List.of();
        List<Long> ordered = new java.util.ArrayList<>(new java.util.LinkedHashSet<>(taskIds));
        List<TaskHandoverRequest> result = new java.util.ArrayList<>();
        for (int start = 0; start < ordered.size(); start += 500) {
            result.addAll(findByTaskIdInAndStatusChunk(
                    ordered.subList(start, Math.min(start + 500, ordered.size())), status));
        }
        return result;
    }
}


