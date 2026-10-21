package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserTeamMemberRequest;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.UserTeamService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 用户—团队关系接口：团队成员关系的维护与双向读取。
 *
 * <p>本类<b>只做请求接入与响应组装</b>：维护资格、部门一致性与存在性都在
 * {@link UserTeamService} 上。操作者身份取自共享认证边界
 * {@link PermissionService#currentActor(String)}，不接受客户端自报用户标识。
 * 路径把团队与用户作为两个资源，对应规格的「按任一端查询得到该端的完整关系集合」。
 *
 * <p>读取入口仍要求已认证：矩阵的团队查看对五个职位都是完全放行，但「完全放行」
 * 不等于「无需登录」。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md 与
 * openspec/specs/backend--team/spec.md。
 */
@RestController
public class UserTeamController {

    private static final String AUTHORIZATION_HEADER = "Authorization";

    private final UserTeamService userTeamService;
    private final PermissionService permissions;
    private final RelationReadGate relationReadGate;

    public UserTeamController(UserTeamService userTeamService,
                              PermissionService permissions,
                              RelationReadGate relationReadGate) {
        this.userTeamService = userTeamService;
        this.permissions = permissions;
        this.relationReadGate = relationReadGate;
    }

    @PostMapping("/api/teams/{teamId}/members")
    public ApiResponse<UserTeamRelationResponse> addMember(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable int teamId,
            @Valid @RequestBody UserTeamMemberRequest request) {
        return ApiResponse.ok(userTeamService.addMember(
                actorId(token), teamId, request.userId()));
    }

    /**
     * 移除成员。
     *
     * <p>以 200 + 统一响应体返回而不是 204：成功与失败同构，客户端只需一套解析逻辑。
     * 目标有效关系不存在时返回 {@code NOT_FOUND}；重复移除不是幂等成功。
     */
    @DeleteMapping("/api/teams/{teamId}/members/{userId}")
    public ApiResponse<Void> removeMember(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable int teamId,
            @PathVariable long userId) {
        userTeamService.removeMember(actorId(token), teamId, userId);
        return ApiResponse.ok();
    }

    /** 团队的有效成员关系，分页。 */
    @GetMapping("/api/teams/{teamId}/members")
    public ApiResponse<PageResult<UserTeamRelationResponse>> members(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable int teamId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(userTeamService.membersOfTeam(
                permissions.currentActor(token), teamId, page, size));
    }

    /** 用户归属的有效团队，分页。 */
    @GetMapping("/api/users/{userId}/teams")
    public ApiResponse<PageResult<UserTeamRelationResponse>> teams(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(userTeamService.teamsOfUser(
                permissions.currentActor(token), userId, page, size));
    }

    private long actorId(String token) {
        return permissions.currentActor(token).id();
    }
}
