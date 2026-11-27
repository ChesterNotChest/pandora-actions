package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;

import org.junit.jupiter.api.Test;
import org.springframework.boot.context.TypeExcludeFilter;
import org.springframework.context.annotation.ClassPathScanningCandidateComponentProvider;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.core.type.filter.AnnotationTypeFilter;
import org.springframework.boot.test.context.TestComponent;

import java.lang.reflect.Constructor;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.PandoraServerApplication;

/**
 * 真实 Spring 扫描 + Boot TestTypeExcludeFilter 的窄隔离回归。
 */
public class FocusedTaskMysqlApplicationIsolationTest {

    @Test
    void defaultScanDiscoversProductionRootButExcludesFocusedHelper() throws Exception {
        var scanner = new ClassPathScanningCandidateComponentProvider(false);
        scanner.addIncludeFilter(new AnnotationTypeFilter(ComponentScan.class));
        scanner.addIncludeFilter(new AnnotationTypeFilter(Configuration.class));
        scanner.addExcludeFilter(bootTestTypeExcludeFilter());

        var scanned = scanner.findCandidateComponents("com.pandora.server");
        assertFalse(scanned.stream().anyMatch(bean ->
                        FocusedTaskMysqlApplication.class.getName().equals(bean.getBeanClassName())),
                "默认生产扫描必须由 Boot TestTypeExcludeFilter 排除 @TestComponent helper");
        assertTrue(scanned.stream().anyMatch(bean ->
                        "com.pandora.server.PandoraServerApplication".equals(bean.getBeanClassName())),
                "扫描器仍应看到真实生产 root app");

        assertTrue(AnnotatedElementUtils.hasAnnotation(
                FocusedTaskMysqlApplication.class, TestComponent.class));
        assertTrue(AnnotatedElementUtils.hasAnnotation(
                FocusedTaskMysqlApplication.class, Configuration.class));

        var explicitScanner = new ClassPathScanningCandidateComponentProvider(false);
        explicitScanner.addIncludeFilter(new AnnotationTypeFilter(Configuration.class));
        assertTrue(explicitScanner.findCandidateComponents("com.pandora.server.tests.TaskTest")
                        .stream().anyMatch(bean -> FocusedTaskMysqlApplication.class.getName()
                                .equals(bean.getBeanClassName())),
                "显式 @SpringBootTest(classes=...) 仍可把 helper 作为配置候选加载");
    }

    private static TypeExcludeFilter bootTestTypeExcludeFilter() throws Exception {
        Class<?> type = Class.forName(
                "org.springframework.boot.test.context.filter.TestTypeExcludeFilter");
        Constructor<?> constructor = type.getDeclaredConstructor();
        constructor.setAccessible(true);
        return (TypeExcludeFilter) constructor.newInstance();
    }
}
