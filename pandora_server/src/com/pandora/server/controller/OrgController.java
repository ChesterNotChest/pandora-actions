package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.OrgDtos;
import com.pandora.server.schema.User;
import com.pandora.server.services.OrgAdminService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 组织架构 —— 树形呈现与逐级建立。
 *
 * <p>「团队归属由负责人决定」这件事在这里有一个可观测的后果：创建团队的请求体里
 * <b>没有</b>部门字段，而返回的团队视图里有一个<b>推导</b>出来的部门。
 */
@RestController
@RequestMapping("/api/org")
public class OrgController {

    private final OrgAdminService orgAdminService;

    public OrgController(OrgAdminService orgAdminService) {
        this.orgAdminService = orgAdminService;
    }

    /** 组织架构树。 */
    @GetMapping("/tree")
    public ApiResponse<OrgDtos.OrgNode> tree(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(orgAdminService.tree());
    }

    @GetMapping("/departments")
    public ApiResponse<List<OrgDtos.DepartmentView>> departments(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(orgAdminService.departments());
    }

    /** 创立部门并任命负责人。创始人或管理员。 */
    @PostMapping("/departments")
    public ApiResponse<OrgDtos.DepartmentView> createDepartment(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody OrgDtos.SaveDepartmentRequest req) {
        return ApiResponse.ok(orgAdminService.createDepartment(user, req));
    }

    @PutMapping("/departments/{id}")
    public ApiResponse<OrgDtos.DepartmentView> updateDepartment(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @Valid @RequestBody OrgDtos.SaveDepartmentRequest req) {
        return ApiResponse.ok(orgAdminService.updateDepartment(user, id, req));
    }

    @DeleteMapping("/departments/{id}")
    public ApiResponse<Void> disableDepartment(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        orgAdminService.disableDepartment(user, id);
        return ApiResponse.ok();
    }

    @PostMapping("/departments/{id}/members")
    public ApiResponse<OrgDtos.DepartmentView> addDepartmentMember(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @RequestBody OrgDtos.MemberRequest req) {
        return ApiResponse.ok(orgAdminService.addDepartmentMember(user, id, req.userId()));
    }

    @DeleteMapping("/departments/{id}/members/{userId}")
    public ApiResponse<OrgDtos.DepartmentView> removeDepartmentMember(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @PathVariable Long userId) {
        return ApiResponse.ok(orgAdminService.removeDepartmentMember(user, id, userId));
    }

    @GetMapping("/teams")
    public ApiResponse<List<OrgDtos.TeamView>> teams(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(orgAdminService.teams());
    }

    /** 在部门内创建团队并任命负责人。部门负责人在本部门内做这一步。 */
    @PostMapping("/teams")
    public ApiResponse<OrgDtos.TeamView> createTeam(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody OrgDtos.SaveTeamRequest req) {
        return ApiResponse.ok(orgAdminService.createTeam(user, req));
    }

    @PutMapping("/teams/{id}")
    public ApiResponse<OrgDtos.TeamView> updateTeam(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @Valid @RequestBody OrgDtos.SaveTeamRequest req) {
        return ApiResponse.ok(orgAdminService.updateTeam(user, id, req));
    }

    @DeleteMapping("/teams/{id}")
    public ApiResponse<Void> disableTeam(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        orgAdminService.disableTeam(user, id);
        return ApiResponse.ok();
    }

    /** 团队负责人把人员加入本团队。 */
    @PostMapping("/teams/{id}/members")
    public ApiResponse<OrgDtos.TeamView> addTeamMember(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @RequestBody OrgDtos.MemberRequest req) {
        return ApiResponse.ok(orgAdminService.addTeamMember(user, id, req.userId()));
    }

    @DeleteMapping("/teams/{id}/members/{userId}")
    public ApiResponse<OrgDtos.TeamView> removeTeamMember(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @PathVariable Long userId) {
        return ApiResponse.ok(orgAdminService.removeTeamMember(user, id, userId));
    }
}
