package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.dao.OptimisticLockingFailureException;
import com.pandora.server.services.shared.BusinessException;

/**
 * 测试专用探针控制器 —— <b>生产代码中不存在故意抛异常的端点</b>。
 *
 * <p>必须是顶层类：{@code @WebMvcTest(controllers = ...)} 无法可靠注册
 * 嵌套静态控制器类。
 */
@RestController
public class ExceptionProbeController {

    record ProbeBody(int count) {}

    @PostMapping("/test/body")
    public int body(@RequestBody ProbeBody body) { return body.count(); }

    @GetMapping("/test/parameter")
    public int parameter(@RequestParam("count") int count) { return count; }

    @GetMapping("/test/conflict")
    public void conflict() { throw new OptimisticLockingFailureException(INTERNAL_SECRET); }

    @GetMapping("/test/forbidden")
    public void forbidden() { throw BusinessException.forbidden(); }

    /** 模拟内部实现细节，绝不允许出现在响应体中。 */
    static final String INTERNAL_SECRET = "内部细节-数据库口令是 hunter2";

    @GetMapping("/test/boom")
    public String boom() {
        throw new IllegalStateException(INTERNAL_SECRET);
    }

    @GetMapping("/test/ok")
    public String ok() {
        return "ok";
    }
}
