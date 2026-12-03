package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.CustomerTaskService;
import com.pandora.server.services.PermissionService;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * 任务—客户连接的 HTTP 入口。
 *
 * <p>{@code /api/customers/task-candidates} 与
 * {@code /api/customers/task-create-candidates} 都是字面路径，必须由本控制器命中，
 * 不能被 {@code /api/customers/{id}} 当成 long 解析。创建前候选不接收 {@code taskId}，
 * 只按当前操作者本人有效 {@code customer_user} 取数。PUT/DELETE 不接受请求体，
 * 成功返回空体。
 */
@RestController
@RequestMapping("/api")
public class CustomerTaskController {

    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final CustomerTaskService customerTasks;
    private final PermissionService permissions;

    public CustomerTaskController(CustomerTaskService customerTasks,
                                  PermissionService permissions) {
        this.customerTasks = customerTasks;
        this.permissions = permissions;
    }

    @GetMapping("/customers/task-candidates")
    public ApiResponse<PageResult<CustomerDtos.Summary>> candidates(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam long taskId,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(customerTasks.candidates(
                permissions.currentActor(token).id(), taskId, keyword, page, size));
    }

    @GetMapping("/customers/task-create-candidates")
    public ApiResponse<PageResult<CustomerDtos.Summary>> creationCandidates(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(customerTasks.creationCandidates(
                permissions.currentActor(token).id(), keyword, page, size));
    }

    @GetMapping("/tasks/{taskId}/customers")
    public ApiResponse<PageResult<CustomerDtos.Detail>> customers(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        PageResult<Map<String, Object>> found = customerTasks.customers(
                permissions.currentActor(token).id(), taskId, page, size);
        return ApiResponse.ok(PageResult.of(
                found.items().stream().map(CustomerDtos.Detail::of).toList(),
                found.page(), found.size(), found.total()));
    }

    @PutMapping("/tasks/{taskId}/customers/{customerId}")
    public ApiResponse<Void> bind(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @PathVariable long customerId) {
        customerTasks.bind(permissions.currentActor(token).id(), taskId, customerId);
        return ApiResponse.ok(null);
    }

    @DeleteMapping("/tasks/{taskId}/customers/{customerId}")
    public ApiResponse<Void> unbind(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @PathVariable long customerId) {
        customerTasks.unbind(permissions.currentActor(token).id(), taskId, customerId);
        return ApiResponse.ok(null);
    }
}
