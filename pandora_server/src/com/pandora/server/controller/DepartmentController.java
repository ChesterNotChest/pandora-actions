package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CountResult;
import com.pandora.server.requests.CreateDepartmentRequest;
import com.pandora.server.requests.DepartmentDetail;
import com.pandora.server.requests.DepartmentListSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.services.DepartmentService;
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
 * 部门接口。
 *
 * <p>控制器只做三件事：接请求、调服务、装响应。权限判定、字段校验与事务都在服务层，
 * 这样同一个规则不会被两个入口各写一遍。
 */
@RestController
@RequestMapping("/api/departments")
@Tag(name = "部门", description = "部门组织单元的读取与维护")
public class DepartmentController {

    private final DepartmentService departmentService;

    public DepartmentController(DepartmentService departmentService) {
        this.departmentService = departmentService;
    }

    /** 分页读取部门集合，支持按部门名过滤。 */
    @GetMapping
    @Operation(summary = "分页读取部门集合", operationId = "departmentList")
    public ApiResponse<PageResult<DepartmentListSummary>> list(@RequestHeader(value = "Authorization", required = false) String token, @RequestParam(required = false) String name,
                                                          @Parameter(description = "页码从 0 起，默认 0", schema = @Schema(type = "integer", format = "int32", minimum = "0", defaultValue = "0")) @RequestParam(required = false) Integer page,
                                                          @Parameter(description = "每页条数，默认 20，范围 1–100", schema = @Schema(type = "integer", format = "int32", minimum = "1", maximum = "100", defaultValue = "20")) @RequestParam(required = false) Integer size) {
        return ApiResponse.ok(departmentService.readDepartments(name, page, size));
    }

    /** 部门数，供管理端首页指标。 */
    @GetMapping("/count")
    @Operation(summary = "读取部门数", operationId = "departmentCount")
    public ApiResponse<CountResult> count(@RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(departmentService.countDepartments());
    }

    /** 读取单个部门详情。 */
    @GetMapping("/{deptId}")
    @Operation(summary = "读取单个部门详情", operationId = "departmentDetail")
    public ApiResponse<DepartmentDetail> detail(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer deptId) {
        return ApiResponse.ok(departmentService.readDepartment(deptId));
    }

    /** 创建部门并任命负责人；只放行管理员与创始人。 */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "创建部门", operationId = "departmentCreate")
    public ApiResponse<DepartmentDetail> create(@RequestHeader(value = "Authorization", required = false) String token, @Valid @RequestBody CreateDepartmentRequest request) {
        return ApiResponse.ok(departmentService.createDepartment(request));
    }

    /** 修改本部门名称与负责人。 */
    @PutMapping("/{deptId}")
    @Operation(summary = "修改部门", operationId = "departmentUpdate")
    public ApiResponse<DepartmentDetail> update(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer deptId,
                                                @Valid @RequestBody UpdateDepartmentRequest request) {
        return ApiResponse.ok(departmentService.updateDepartment(deptId, request));
    }

    /** 逻辑删除部门，并一并逻辑删除下属团队。 */
    @DeleteMapping("/{deptId}")
    @Operation(summary = "逻辑删除部门", operationId = "departmentDelete")
    public ApiResponse<Void> delete(@RequestHeader(value = "Authorization", required = false) String token, @PathVariable Integer deptId) {
        departmentService.deleteDepartment(deptId);
        return ApiResponse.ok();
    }
}
