package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import com.pandora.server.services.shared.BusinessDate;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;

/**
 * 测试装配用的业务日历。
 *
 * <p>默认取真实时钟 + 默认业务时区 {@code +08:00}；需要跨日边界时用
 * {@link #atInstant(Instant)} 固定瞬时，让「业务今天」与 JVM 的 UTC 日期不同。
 */
public final class TestBusinessDate {

    private TestBusinessDate() {
    }

    public static BusinessDate configured() {
        return new BusinessDate(Clock.systemUTC(), "+08:00");
    }

    public static BusinessDate atInstant(Instant instant) {
        return new BusinessDate(Clock.fixed(instant, ZoneOffset.UTC), "+08:00");
    }
}
