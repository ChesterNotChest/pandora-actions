package com.pandora.server.tests;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

/**
 * 可手动推进的时钟。
 *
 * <p>会话的绝对有效期以天计、登录防护的窗口以分钟计 —— 靠 sleep 去等这些
 * 时长，测试要么很慢，要么很不稳。把时间做成可以往前拨的，测「到期」和
 * 「恢复」就变成了普通断言。
 */
final class MutableClock extends Clock {

    private Instant instant;
    private final ZoneId zone;

    MutableClock() {
        this(Instant.parse("2026-10-16T00:00:00Z"), ZoneOffset.UTC);
    }

    private MutableClock(Instant instant, ZoneId zone) {
        this.instant = instant;
        this.zone = zone;
    }

    /** 把当前时刻往前拨一段。 */
    void advance(Duration amount) {
        instant = instant.plus(amount);
    }

    @Override
    public ZoneId getZone() {
        return zone;
    }

    @Override
    public Clock withZone(ZoneId newZone) {
        return new MutableClock(instant, newZone);
    }

    @Override
    public Instant instant() {
        return instant;
    }
}
