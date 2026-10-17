package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.services.UserDepartmentService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 用户—部门关系接口。
 *
 * <p>查询按任一端给出该端的完整关系集合；维护的两个操作都是幂等的 ——
 * 重复提交保持成功，而不是把「你要的状态已经在了」报成冲突。
 */
@RestController
@RequestMapping("/api/user-departments")
@Tag(name = "用户—部门关系", description = "用户与部门的多对多归属关系")
public class UserDepartmentController {

    private final UserDepartmentService userDepartmentService;

    public UserDepartmentController(UserDepartmentService userDepartmentService) {
        this.userDepartmentService = userDepartmentService;
    }

    /** 按用户端或部门端读取关系集合；必须恰好给出一端。 */
    @GetMapping
    @Operation(summary = "按任一端读取用户—部门关系集合", operationId = "userDepartmentRead")
    public ApiResponse<List<UserDepartmentEntry>> read(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(required = false) Long userId,
                                                       @RequestParam(required = false) Integer deptId) {
        return ApiResponse.ok(userDepartmentService.readRelations(userId, deptId));
    }

    /** 新增一条归属关系。 */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "新增用户—部门关系", operationId = "userDepartmentAdd")
    public ApiResponse<UserDepartmentEntry> add(@RequestHeader(value = "Authorization", required = false) String token, @RequestBody CreateUserDepartmentRequest request) {
        return ApiResponse.ok(userDepartmentService.add(request));
    }

    /** 移除一条归属关系。 */
    @DeleteMapping
    @Operation(summary = "移除用户—部门关系", operationId = "userDepartmentRemove")
    public ApiResponse<Void> remove(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(required = false) Long userId,
                                    @RequestParam(required = false) Integer deptId) {
        userDepartmentService.remove(userId, deptId);
        return ApiResponse.ok();
    }
}
