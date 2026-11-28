package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.DailyItemService;
import com.pandora.server.services.PermissionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.List;

/**
 * 私有每日事项接口。
 *
 * <p>身份只来自共享 {@link PermissionService#currentActor(String)} 的 Bearer 凭据；
 * 控制器只把 actor id 转给 Service，不转发角色，也不读取客户端 owner。
 * 查询与路径中的 owner 都不是接口契约的一部分；路径只接受 {@code {id}}。
 */
@RestController
@RequestMapping(DailyItemController.BASE_PATH)
@Tag(name = "每日事项")
public class DailyItemController {

    public static final String BASE_PATH = "/api/daily-items";
    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final PermissionService permissions;
    private final DailyItemService dailyItems;

    public DailyItemController(PermissionService permissions, DailyItemService dailyItems) {
        this.permissions = permissions;
        this.dailyItems = dailyItems;
    }

    @GetMapping
    @Operation(operationId = "dailyItemList", summary = "读取每日事项范围")
    public ApiResponse<List<DailyItemView>> list(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Parameter(required = true)
            @RequestParam(value = "start_time_from", required = false) String startTimeFrom,
            @Parameter(required = true)
            @RequestParam(value = "start_time_to", required = false) String startTimeTo) {
        long actorId = permissions.currentActor(token).id();
        Instant from = parseInstant(startTimeFrom, "start_time_from");
        Instant to = parseInstant(startTimeTo, "start_time_to");
        if (!from.isBefore(to)) {
            throw ApiException.validation("start_time_to", "结束时间必须晚于开始时间");
        }
        return ApiResponse.ok(dailyItems.list(actorId, from, to));
    }

    @PostMapping
    @Operation(operationId = "dailyItemCreate", summary = "创建每日事项")
    public ApiResponse<DailyItemView> create(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Valid @RequestBody DailyItemCreateRequest request) {
        return ApiResponse.ok(dailyItems.create(permissions.currentActor(token).id(), request));
    }

    @PatchMapping("/{id}")
    @Operation(operationId = "dailyItemUpdate", summary = "部分更新每日事项")
    public ApiResponse<DailyItemView> update(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long id,
            @Valid @RequestBody DailyItemEditRequest request) {
        return ApiResponse.ok(dailyItems.edit(permissions.currentActor(token).id(), id, request));
    }

    @DeleteMapping("/{id}")
    @Operation(operationId = "dailyItemDelete", summary = "逻辑删除每日事项")
    public ApiResponse<Void> delete(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long id) {
        dailyItems.delete(permissions.currentActor(token).id(), id);
        return ApiResponse.ok();
    }

    private static Instant parseInstant(String value, String field) {
        if (value == null || value.isBlank()) {
            throw ApiException.validation(field, "时间不能为空");
        }
        return BusinessTime.parseApiInstant(value, field);
    }
}
