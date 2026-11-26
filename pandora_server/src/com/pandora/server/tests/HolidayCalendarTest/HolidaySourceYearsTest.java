package com.pandora.server.tests.HolidayCalendarTest;

import com.pandora.server.tests.*;

import com.pandora.server.services.HolidayCalendarModule.HolidaySourceYears;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class HolidaySourceYearsTest {

    private static final LocalDate CURRENT = LocalDate.of(2026, 11, 6);

    @Test
    void resolvesEveryYearFromSourceEarliestThroughCurrentYear() {
        List<Integer> years = HolidaySourceYears.resolve(2007, CURRENT);

        assertEquals(20, years.size());
        assertEquals(2007, years.get(0));
        assertEquals(2026, years.get(years.size() - 1));
        assertEquals(27, HolidaySourceYears.resolve(2000, CURRENT).size());
        assertEquals(List.of(2026), HolidaySourceYears.resolve(2026, CURRENT));
    }

    @Test
    void recalculatesAcrossBusinessYearBoundary() {
        assertEquals(2007, HolidaySourceYears.resolve(
                2007, LocalDate.of(2026, 12, 31)).get(0));
        List<Integer> afterNewYear = HolidaySourceYears.resolve(
                2007, LocalDate.of(2027, 1, 1));
        assertEquals(21, afterNewYear.size());
        assertEquals(2027, afterNewYear.get(afterNewYear.size() - 1));
    }

    @Test
    void doesNotApplyAnArtificialFiftyYearCap() {
        List<Integer> longHistory = HolidaySourceYears.resolve(
                1900, LocalDate.of(2026, 1, 1));
        assertEquals(127, longHistory.size());
        assertEquals(1900, longHistory.get(0));
        assertEquals(2026, longHistory.get(longHistory.size() - 1));
    }

    @Test
    void rejectsFutureEarliestYearAndNonPositiveYears() {
        assertThrows(IllegalArgumentException.class,
                () -> HolidaySourceYears.resolve(2027, CURRENT));
        assertThrows(IllegalArgumentException.class,
                () -> HolidaySourceYears.resolve(0, CURRENT));
        assertThrows(IllegalArgumentException.class,
                () -> HolidaySourceYears.resolve(2007, LocalDate.of(0, 1, 1)));
    }
}
