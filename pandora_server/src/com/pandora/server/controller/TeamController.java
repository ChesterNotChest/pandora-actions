package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.services.TeamService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * 团队接口。
 *
 * <p>团队所属部门只有创建时能指定；修改请求里带着部门标识会被判为改属并拒绝。
 * 这条规则写在服务层，控制器不为它开例外。
 */
@RestController
@RequestMapping("/api/teams")
@Tag(name = "团队", description = "团队组织单元的读取与维护")
public class TeamController {

    private final TeamService teamService;

    public TeamController(TeamService teamService) {
        this.teamService = teamService;
    }

    /** 分页读取团队集合，支持按团队名过滤。 */
    @GetMapping
    @Operation(summary = "分页读取团队集合", operationId = "teamList")
    public ApiResponse<PageResult<TeamSummary>> list(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(required = false) String name,
                                                     @Parameter(description = "页码从 0 起，默认 0", schema = @Schema(type = "integer", format = "int32", minimum = "0", defaultValue = "0")) @RequestParam(required = false) Integer page,
                                                     @Parameter(description = "每页条数，默认 20，范围 1–100", schema = @Schema(type = "integer", format = "int32", minimum = "1", maximum = "100", defaultValue = "20")) @RequestParam(required = false) Integer size) {
        return ApiResponse.ok(teamService.readTeams(name, page, size));
    }

    /** 团队数，供管理端首页指标。 */
    @GetMapping("/count")
    @Operation(summary = "读取团队数", operationId = "teamCount")
    public ApiResponse<CountResult> count(@RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(teamService.countTeams());
    }

    /** 读取单个团队详情。 */
    @GetMapping("/{teamId}")
    @Operation(summary = "读取单个团队详情", operationId = "teamDetail")
    public ApiResponse<TeamDetail> detail(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer teamId) {
        return ApiResponse.ok(teamService.readTeam(teamId));
    }

    /** 在已存在部门下创建团队并任命负责人。 */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "创建团队", operationId = "teamCreate")
    public ApiResponse<TeamDetail> create(@RequestHeader(value = "Authorization", required = false) String token, @Valid @RequestBody CreateTeamRequest request) {
        return ApiResponse.ok(teamService.createTeam(request));
    }

    /** 修改团队名称与负责人；请求携带部门标识时按改属请求拒绝。 */
    @PutMapping("/{teamId}")
    @Operation(summary = "修改团队", operationId = "teamUpdate")
    public ApiResponse<TeamDetail> update(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer teamId,
                                          @Valid @RequestBody UpdateTeamRequest request) {
        return ApiResponse.ok(teamService.updateTeam(teamId, request));
    }

    /** 逻辑删除团队。 */
    @DeleteMapping("/{teamId}")
    @Operation(summary = "逻辑删除团队", operationId = "teamDelete")
    public ApiResponse<Void> delete(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer teamId) {
        teamService.deleteTeam(teamId);
        return ApiResponse.ok();
    }
}
