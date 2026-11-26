package com.pandora.server.services.shared;

import com.pandora.server.services.*;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;

/**
 * 业务自然日。日期本身没有时区：同一天由业务时区从 UTC 瞬时换算得到。
 *
 * <p>业务时区由 {@code BUSINESS_ZONE} 配置，默认 {@code +08:00}，不再强制
 * UTC+08:00。日志日期、报告归属日等 DATE 字段继续使用本类，不转成时刻。
 */
@Component
public class BusinessDate {

    private final Clock clock;
    private final ZoneId zone;

    @Autowired
    public BusinessDate(Clock clock, ZoneId businessZone) {
        this.clock = clock;
        this.zone = businessZone;
    }

    /** 兼容旧测试与显式装配：只接受固定偏移 ±HH:MM。 */
    public BusinessDate(Clock clock, String configuredZone) {
        this(clock, ServerClock.parseBusinessOffset(configuredZone));
    }

    public LocalDate today() {
        return LocalDate.now(clock.withZone(zone));
    }

    /** 服务端当前瞬时；日志「新建后 24 小时」窗口用它做时间戳减法。 */
    public java.time.Instant now() {
        return clock.instant();
    }

    public ZoneId zone() {
        return zone;
    }
}
