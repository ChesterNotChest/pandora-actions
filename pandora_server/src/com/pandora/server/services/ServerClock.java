package com.pandora.server.services;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;
import java.time.ZoneId;

/**
 * 服务端唯一时钟：固定东八区。
 *
 * <p>合并 dev 后曾同时存在两个 {@code Clock} 豆（本类的 UTC 与任务模块的东八区），
 * 应用启动即因注入歧义失败。统一为一个东八区时钟：
 * <ul>
 *   <li>任务按 {@code LocalDateTime.now(clock)} 写创建/完成时间，完成率又按东八区
 *       自然月归属 —— 时钟必须是东八区，否则月末边界会错八小时；</li>
 *   <li>{@link BusinessDate} 在此之上再 {@code withZone} 一次，同一瞬时、同一业务日；</li>
 *   <li>{@link GoalService} 只用 {@code clock.instant()}，时区不影响它。</li>
 * </ul>
 */
@Configuration
public class ServerClock {

    @Bean
    public Clock businessClock() {
        return Clock.system(ZoneId.of("Asia/Shanghai"));
    }
}
