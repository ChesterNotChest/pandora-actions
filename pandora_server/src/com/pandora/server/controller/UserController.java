package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserService;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.Operation;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import java.util.List;

/**
 * 人员管理。人员列表、详情、录入、变更、离职、重置口令与在岗计数。
 *
 * <p>本控制器只接参数、调服务、装响应。<b>本层不做任何「哪种职位能调哪个
 * 接口」的判断</b>：越权判定只有一处，在服务层经 {@code PermissionService}
 * 按权限矩阵发生。
 *
 * <p>动作本身的边界在这里是可见的：「重置口令」是独立端点，与「变更资料」
 * 分开 —— 有资料修改权限不等于可以改别人的口令。
 *
 * <p>响应里永远没有口令：唯一的例外是录入与重置完成后的一次性交付，
 * 它只在当次响应里出现一次。
 */
@RestController
@RequestMapping("/api/users")
public class UserController {

    private final PermissionService permissions;
    private final UserService userService;

    public UserController(PermissionService permissions,
                          UserService userService) {
        this.permissions = permissions;
        this.userService = userService;
    }

    /**
     * 人员列表。
     *
     * @param token   认证模块签发的凭据；身份由服务端解析，不接收客户端自报
     * @param page    页码，从 0 起
     * @param size    页大小
     * @param status  在职状态筛选：ENABLED、DISABLED 或 ALL；缺省为 ENABLED
     * @param keyword 内容关键词，匹配姓名/登录名/电话；缺省或空白不限制
     */
    public ApiResponse<PageResult<UserDtos.Summary>> list(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @Parameter(description = "在职状态：ENABLED、DISABLED 或 ALL；缺省 ENABLED")
            @RequestParam(name = "status", required = false) String status,
            @Parameter(description = "内容关键词：姓名/登录名/电话号码的不区分大小写字面子串；缺省或空白不限制")
            @RequestParam(name = "keyword", required = false) String keyword,
            @RequestParam(required = false) Integer departmentId,
            @RequestParam(required = false) Integer teamId,
            @RequestParam(defaultValue = "false") boolean pool) {
        if (departmentId != null || teamId != null || pool) {
            return ApiResponse.ok(userService.list(permissions.currentActor(token), page, size, status, keyword,
                    new UserDtos.TableQuery(null, null, null, null, null, null, null,
                            departmentId, teamId, pool)));
        }
        return ApiResponse.ok(userService.list(
                permissions.currentActor(token), page, size, status, keyword));
    }

    @GetMapping
    @Operation(operationId = "list")
    public ApiResponse<PageResult<UserDtos.Summary>> listTable(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @Parameter(description = "在职状态：ENABLED、DISABLED 或 ALL；缺省 ENABLED")
            @RequestParam(required = false) String status,
            @Parameter(description = "内容关键词：姓名/登录名/电话号码的不区分大小写字面子串；缺省或空白不限制")
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) Integer departmentId,
            @RequestParam(required = false) Integer teamId,
            @RequestParam(defaultValue = "false") boolean pool,
            @RequestParam(required = false) String realName,
            @RequestParam(required = false) String username,
            @RequestParam(required = false) String phone,
            @RequestParam(required = false) List<String> positions,
            @RequestParam(required = false) List<String> statuses,
            @RequestParam(required = false) String sortBy,
            @RequestParam(required = false) String sortDirection) {
        if (realName == null && username == null && phone == null && positions == null && statuses == null
                && sortBy == null && sortDirection == null) {
            return list(token, page, size, status, keyword, departmentId, teamId, pool);
        }
        return ApiResponse.ok(userService.list(permissions.currentActor(token), page, size, status, keyword,
                new UserDtos.TableQuery(realName, username, phone, positions, statuses, sortBy, sortDirection,
                        departmentId, teamId, pool)));
    }

    /**
     * 在岗人数。
     *
     * <p>路径比 {@code /{userId}} 更具体，故不会被它抢走。
     *
     * @param token 认证模块签发的凭据
     */
    @GetMapping("/active-count")
    public ApiResponse<UserDtos.ActiveCount> activeCount(
            @RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(userService.activeCount(permissions.currentActor(token)));
    }

    /**
     * 人员详情。
     *
     * @param token  认证模块签发的凭据
     * @param userId 目标用户
     */
    @GetMapping("/{userId}")
    public ApiResponse<UserDtos.Detail> detail(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable Long userId) {
        var actor = permissions.currentActor(token);
        return ApiResponse.ok(userService.detail(actor, userId));
    }

    /**
     * 录入人员。初始密码由系统生成，在本次响应里一次性交付。
     *
     * @param token   认证模块签发的凭据
     * @param request 录入请求；其中不接受任何密码字段
     */
    @PostMapping
    public ApiResponse<UserDtos.InitialPasswordDelivered> create(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody UserDtos.CreateRequest request) {
        return ApiResponse.ok(userService.create(permissions.currentActor(token), request));
    }

    /**
     * 变更人员资料。
     *
     * @param token   认证模块签发的凭据
     * @param userId  目标用户
     * @param request 变更请求
     */
    @PutMapping("/{userId}")
    public ApiResponse<UserDtos.Detail> update(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable Long userId,
            @RequestBody UserDtos.UpdateRequest request) {
        return ApiResponse.ok(userService.update(permissions.currentActor(token), userId, request));
    }

    /**
     * 办理离职：置 DISABLED，记录保留。
     *
     * @param token  认证模块签发的凭据
     * @param userId 目标用户
     */
    @PostMapping("/{userId}/disable")
    public ApiResponse<Void> disable(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable Long userId) {
        userService.disable(permissions.currentActor(token), userId);
        return ApiResponse.ok();
    }

    /**
     * 重置他人密码：独立授权动作。
     *
     * <p>与「变更资料」分开是规格要求。新密码由系统生成，只在本次响应里
     * 一次性交付，之后读不出来。
     *
     * @param token  认证模块签发的凭据
     * @param userId 目标用户
     */
    @PostMapping("/{userId}/password-reset")
    public ApiResponse<UserDtos.InitialPasswordDelivered> resetPassword(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable Long userId) {
        return ApiResponse.ok(userService.resetPassword(permissions.currentActor(token), userId));
    }
}
