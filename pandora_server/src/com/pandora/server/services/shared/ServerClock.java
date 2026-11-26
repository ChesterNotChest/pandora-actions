package com.pandora.server.services.shared;

import com.pandora.server.services.*;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;
import java.time.DateTimeException;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 服务端唯一时钟与时区配置。
 *
 * <p>时钟固定为 UTC，并以毫秒为节拍：所有表示瞬时的持久化值、会话过期比较和
 * API 输出都从这一个时钟取得，不读取 JVM、数据库会话或终端默认时区。
 *
 * <p>业务时区只接受固定偏移 {@code ±HH:MM}，范围 {@code -12:00..+14:00}，
 * 默认 {@code +08:00}。不接受 {@code Asia/Shanghai} 这类地理时区：前端与新主
 * 规格使用同一固定偏移配置，避免 DST 规则在两端产生差异。空值或非法值在启动时
 * 明确失败。
 */
@Configuration
public class ServerClock {

    private static final Pattern FIXED_OFFSET = Pattern.compile("^([+-])(\\d{2}):(\\d{2})$");

    @Bean
    public Clock clock() {
        return Clock.tickMillis(ZoneOffset.UTC);
    }

    @Bean
    public ZoneId businessZone(@Value("${pandora.business-zone:+08:00}") String configuredZone) {
        return parseBusinessOffset(configuredZone);
    }

    /**
     * 解析并校验业务固定偏移。
     *
     * @throws IllegalArgumentException 空、格式不是 {@code ±HH:MM} 或超出范围
     */
    public static ZoneOffset parseBusinessOffset(String configuredZone) {
        if (configuredZone == null || configuredZone.isBlank()) {
            throw new IllegalArgumentException("业务时区不能为空，格式必须为 ±HH:MM");
        }
        String value = configuredZone.trim();
        Matcher matcher = FIXED_OFFSET.matcher(value);
        if (!matcher.matches()) {
            throw new IllegalArgumentException("业务时区格式必须为 ±HH:MM: " + configuredZone);
        }
        int hours = Integer.parseInt(matcher.group(2));
        int minutes = Integer.parseInt(matcher.group(3));
        if (minutes > 59) {
            throw new IllegalArgumentException("业务时区分钟必须在 00..59: " + configuredZone);
        }
        int totalMinutes = hours * 60 + minutes;
        if (matcher.group(1).equals("-")) {
            totalMinutes = -totalMinutes;
        }
        if (totalMinutes < -12 * 60 || totalMinutes > 14 * 60) {
            throw new IllegalArgumentException("业务时区必须在 -12:00..+14:00: " + configuredZone);
        }
        try {
            return ZoneOffset.of(value);
        } catch (DateTimeException ex) {
            throw new IllegalArgumentException("业务时区配置无效: " + configuredZone, ex);
        }
    }
}
