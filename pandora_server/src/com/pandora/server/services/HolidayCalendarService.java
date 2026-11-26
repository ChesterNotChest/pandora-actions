package com.pandora.server.services;

import com.pandora.server.services.HolidayCalendarModule.*;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

/** 公共节假日日历门面；刷新与查询使用同一个实现及快照。 */
@Service
public class HolidayCalendarService {
    public static final Duration DEFAULT_MAX_AGE = HolidayCalendarOperations.DEFAULT_MAX_AGE;

    private final HolidayCalendarOperations operations;

    public HolidayCalendarService(HolidayCalendarOperations operations) {
        this.operations = operations;
    }

    public void refresh(HolidayCalendarSource source) {
        operations.refresh(source);
    }

    public void refresh(HolidayCalendarSourcePlan plan) {
        operations.refresh(plan);
    }

    public HolidayCalendarLookup lookup(LocalDate date) {
        return operations.lookup(date);
    }

    public HolidayCalendarLookup lookup(LocalDate date, HolidayCalendarStalenessPolicy policy) {
        return operations.lookup(date, policy);
    }

    public List<HolidayCalendarLookup> range(LocalDate startInclusive, LocalDate endExclusive) {
        return operations.range(startInclusive, endExclusive);
    }

    public List<HolidayCalendarLookup> range(LocalDate startInclusive, LocalDate endExclusive, HolidayCalendarStalenessPolicy policy) {
        return operations.range(startInclusive, endExclusive, policy);
    }

    public HolidayCalendarRangeResult rangeWithDiagnostics(LocalDate startInclusive, LocalDate endExclusive) {
        return operations.rangeWithDiagnostics(startInclusive, endExclusive);
    }

    public HolidayCalendarRangeResult rangeWithDiagnostics(LocalDate startInclusive, LocalDate endExclusive, HolidayCalendarStalenessPolicy policy) {
        return operations.rangeWithDiagnostics(startInclusive, endExclusive, policy);
    }

    public Optional<HolidayCalendarMetadata> metadata() {
        return operations.metadata();
    }

    public Optional<HolidayCalendarError> lastError() {
        return operations.lastError();
    }
}
