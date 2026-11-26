package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

/** 可推进的测试时钟，避免为验证过期去 sleep。 */
public final class MutableClock extends Clock {

    private Instant current;
    private final ZoneId zone;

    MutableClock(Instant start, ZoneId zone) {
        this.current = start;
        this.zone = zone;
    }

    public static MutableClock utc(String instant) {
        return new MutableClock(Instant.parse(instant), ZoneOffset.UTC);
    }

    public void advance(Duration duration) {
        current = current.plus(duration);
    }

    @Override
    public ZoneId getZone() {
        return zone;
    }

    @Override
    public Clock withZone(ZoneId newZone) {
        return new MutableClock(current, newZone);
    }

    @Override
    public Instant instant() {
        return current;
    }
}
