package com.pandora.server.repositories.GoalRepository;

import com.pandora.server.repositories.*;

import com.pandora.server.requests.GoalView;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.GoalState;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import java.util.List;
import java.util.Optional;

public interface GoalRepository extends Repository<Goal, Long> {
    Goal save(Goal goal);
    @Query("select g from Goal g where g.id=:id and g.disabled=false")
    Optional<Goal> findActive(long id);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select g from Goal g where g.id=:id and g.disabled=false")
    Optional<Goal> lockActive(long id);
    @Query("select new com.pandora.server.requests.GoalView(g.id,g.content,g.creatorId,g.editedAt,g.state) "
            + "from Goal g where g.disabled=false and (:state is null or g.state=:state) order by g.id")
    List<GoalView> page(GoalState state, Pageable pageable);
    @Query("select count(g) from Goal g where g.disabled=false and (:state is null or g.state=:state)")
    long countActive(GoalState state);
}
