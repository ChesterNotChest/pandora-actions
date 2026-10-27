package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PersonCalendarOverview;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.PersonCalendarService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 人员维度的只读概览接口。
 *
 * <p>当前只有一个目标员工月概览：以人员级任务查看资格为唯一门禁，返回最小资料与
 * 目标月任务计数。人员目录的可见性不是授权；本控制器不提供目标页的编辑动作。
 */
@RestController
@RequestMapping("/api/people")
@Tag(name = "人员概览", description = "目标员工月概览，只读")
public class PeopleController {

    private final PersonCalendarService overview;
    private final PermissionService permissions;

    public PeopleController(PersonCalendarService overview, PermissionService permissions) {
        this.overview = overview;
        this.permissions = permissions;
    }

    /**
     * 目标员工月概览。
     *
     * @param personId 目标人员
     * @param month    业务月 {@code YYYY-MM}；缺省为当前业务月
     */
    @GetMapping("/{personId}/calendar-overview")
    @Operation(summary = "目标员工月概览", operationId = "personCalendarOverview")
    public ApiResponse<PersonCalendarOverview> calendarOverview(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long personId,
            @Parameter(description = "业务月 YYYY-MM；缺省当前业务月")
            @RequestParam(required = false) String month) {
        return ApiResponse.ok(overview.overview(
                permissions.currentActor(token).id(), personId, month));
    }
}
