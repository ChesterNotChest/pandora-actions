package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import org.springframework.boot.autoconfigure.EnableAutoConfiguration;
import org.springframework.boot.persistence.autoconfigure.EntityScan;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;

/**
 * 只在显式 @SpringBootTest(classes=...) 中使用的 B 聚焦图入口。
 *
 * <p>保持普通 @Configuration（非 @SpringBootConfiguration/@TestConfiguration），使 Boot
 * 显式 classes 路径停止向上搜索生产 root app；同时标记 @TestComponent，使默认生产
 * ComponentScan 的真实 TestTypeExcludeFilter 排除本 helper。它不加载生产 validator。
 */
@Configuration(proxyBeanMethods = false)
@TestComponent
@EnableAutoConfiguration
@EntityScan("com.pandora.server.schema")
@EnableJpaRepositories("com.pandora.server.repositories")
public class FocusedTaskMysqlApplication {
}
