package com.pandora.server.repositories.TaskRepository;

import com.pandora.server.schema.TaskHandoverRequest;
import jakarta.persistence.LockModeType;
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
}


