package com.pandora.server.services;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import java.time.*;

@Component
public class BusinessDate {
    private final Clock clock;
    private final ZoneOffset zone;
    public BusinessDate(Clock clock, @Value("${pandora.business-zone:+08:00}") String configuredZone) {
        this.clock = clock;
        this.zone = ZoneOffset.of(configuredZone);
        if (!zone.equals(ZoneOffset.ofHours(8))) throw new IllegalArgumentException("业务时区须为 UTC+08:00");
    }
    public LocalDate today() { return LocalDate.now(clock.withZone(zone)); }
}
