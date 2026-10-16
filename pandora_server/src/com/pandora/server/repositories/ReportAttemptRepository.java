package com.pandora.server.repositories;

import com.pandora.server.schema.ReportAttempt;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import java.time.LocalDate;
import java.util.Optional;

public interface ReportAttemptRepository extends Repository<ReportAttempt,Long> {
    ReportAttempt save(ReportAttempt attempt);
    @Query("select a from ReportAttempt a where a.holderId=:holder and a.date=:date")
    Optional<ReportAttempt> daily(long holder, LocalDate date);
}
