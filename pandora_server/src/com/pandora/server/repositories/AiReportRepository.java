package com.pandora.server.repositories;

import com.pandora.server.schema.AiReport;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import java.time.LocalDate;
import java.util.Optional;

public interface AiReportRepository extends Repository<AiReport,Long> {
    AiReport save(AiReport report);
    @Query("select r from AiReport r where r.holderId=:holder and r.date=:date and r.disabled=false")
    Optional<AiReport> daily(long holder, LocalDate date);
}
