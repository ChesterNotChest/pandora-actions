package com.pandora.server.tests;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 测试专用探针控制器 —— <b>生产代码中不存在故意抛异常的端点</b>。
 *
 * <p>必须是顶层类：{@code @WebMvcTest(controllers = ...)} 无法可靠注册
 * 嵌套静态控制器类。
 */
@RestController
public class ExceptionProbeController {

    /** 模拟内部实现细节，绝不允许出现在响应体中。 */
    static final String INTERNAL_SECRET = "内部细节-数据库口令是 hunter2";

    @GetMapping("/test/boom")
    public String boom() {
        throw new IllegalStateException(INTERNAL_SECRET);
    }

    /**
     * 模拟「入参取值不在集合内」—— 与 {@code JobTitle.of("中级工程师")} 抛出的
     * 是同一个类型与同一句措辞。它是请求的问题，应当得到 400 而不是 500。
     */
    @GetMapping("/test/bad-input")
    public String badInput() {
        throw new IllegalArgumentException("职称网格中没有该名称: 中级工程师");
    }

    @GetMapping("/test/ok")
    public String ok() {
        return "ok";
    }
}
