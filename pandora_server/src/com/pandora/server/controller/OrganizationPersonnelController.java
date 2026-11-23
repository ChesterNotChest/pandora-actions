package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.TeamService;
import io.swagger.v3.oas.annotations.Operation;
import org.springframework.web.bind.annotation.*;

/** 归属写入和负责人任免的唯一HTTP入口；资料及普通组织修改不接受这些字段。 */
@RestController
@RequestMapping("/api")
public class OrganizationPersonnelController {
    private final OrganizationPersonnelService personnel;
    private final PermissionService permissions;
    private final DepartmentService departments;
    private final TeamService teams;
    public OrganizationPersonnelController(OrganizationPersonnelService personnel,
            PermissionService permissions, DepartmentService departments, TeamService teams) {
        this.personnel=personnel; this.permissions=permissions; this.departments=departments; this.teams=teams;
    }
    public record DepartmentAssignment(Integer departmentId) {}
    public record TeamAssignment(Integer teamId) {}
    public record LeaderAppointment(Long userId) {}

    @PostMapping("/users/{userId}/restore")
    @Operation(operationId="userRestore",summary="复职并清空组织归属回员工池")
    public ApiResponse<Void> restore(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Long userId) {
        personnel.restore(permissions.currentActor(token),userId);return ApiResponse.ok();
    }

    @PutMapping("/users/{userId}/department")
    @Operation(operationId="userAssignDepartment",summary="分配到部门直属普通成员栈")
    public ApiResponse<OrganizationPersonnelService.Affiliation> department(
            @RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Long userId,@RequestBody DepartmentAssignment request) {
        return ApiResponse.ok(personnel.assignDepartment(permissions.currentActor(token),userId,request.departmentId()));
    }
    @DeleteMapping("/users/{userId}/department")
    @Operation(operationId="userClearDepartment",summary="清空组织归属回员工池")
    public ApiResponse<OrganizationPersonnelService.Affiliation> clearDepartment(
            @RequestHeader(value="Authorization",required=false) String token,@PathVariable Long userId) {
        return ApiResponse.ok(personnel.clearDepartment(permissions.currentActor(token),userId));
    }
    @PutMapping("/users/{userId}/team")
    @Operation(operationId="userAssignTeam",summary="分配到团队普通成员栈")
    public ApiResponse<OrganizationPersonnelService.Affiliation> team(
            @RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Long userId,@RequestBody TeamAssignment request) {
        return ApiResponse.ok(personnel.assignTeam(permissions.currentActor(token),userId,request.teamId()));
    }
    @DeleteMapping("/users/{userId}/team")
    @Operation(operationId="userClearTeam",summary="移除团队归属保留部门")
    public ApiResponse<OrganizationPersonnelService.Affiliation> clearTeam(
            @RequestHeader(value="Authorization",required=false) String token,@PathVariable Long userId) {
        return ApiResponse.ok(personnel.clearTeam(permissions.currentActor(token),userId));
    }
    @PutMapping("/departments/{deptId}/leader")
    @Operation(operationId="departmentAppointLeader",summary="任命部门负责人")
    public ApiResponse<Void> departmentLeader(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Integer deptId,@RequestBody LeaderAppointment request) {
        departments.appointLeader(deptId,request.userId()); return ApiResponse.ok();
    }
    @DeleteMapping("/departments/{deptId}/leader")
    @Operation(operationId="departmentClearLeader",summary="解除部门负责人任命")
    public ApiResponse<Void> clearDepartmentLeader(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Integer deptId) { departments.clearLeader(deptId);return ApiResponse.ok(); }
    @PutMapping("/teams/{teamId}/leader")
    @Operation(operationId="teamAppointLeader",summary="任命团队负责人")
    public ApiResponse<Void> teamLeader(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Integer teamId,@RequestBody LeaderAppointment request) {
        teams.appointLeader(teamId,request.userId());return ApiResponse.ok();
    }
    @DeleteMapping("/teams/{teamId}/leader")
    @Operation(operationId="teamClearLeader",summary="解除团队负责人任命")
    public ApiResponse<Void> clearTeamLeader(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable Integer teamId) {teams.clearLeader(teamId);return ApiResponse.ok();}
}
