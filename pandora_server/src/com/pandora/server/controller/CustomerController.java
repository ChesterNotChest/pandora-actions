package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.CustomerLiaisonService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.PermissionService;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.media.Schema;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** 客户资料、客户会员投影与客户授权的 HTTP 入口；控制器只解析请求。 */
@RestController
@RequestMapping("/api/customers")
public class CustomerController {

    private final PermissionService permissions;
    private final CustomerService customers;
    private final CustomerLiaisonService liaisons;
    private final CustomerUserService users;

    public CustomerController(PermissionService permissions, CustomerService customers,
                              CustomerLiaisonService liaisons, CustomerUserService users) {
        this.permissions = permissions;
        this.customers = customers;
        this.liaisons = liaisons;
        this.users = users;
    }

    @GetMapping
    public ApiResponse<PageResult<CustomerDtos.Detail>> page(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        PageResult<java.util.Map<String, Object>> result =
                customers.page(permissions.currentActor(token), keyword, page, size);
        return ApiResponse.ok(PageResult.of(
                result.items().stream().map(CustomerDtos.Detail::of).toList(),
                result.page(), result.size(), result.total()));
    }

    /** APP 客户目录：分组位置 + 分页明细；原有 GET /api/customers 契约不变。 */
    @GetMapping("/directory")
    public ApiResponse<CustomerDtos.DirectoryView> directory(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @Parameter(schema = @Schema(type = "string",
                    allowableValues = {"ENTERPRISE", "PERSONAL"}))
            @RequestParam(required = false) String customerType) {
        return ApiResponse.ok(
                customers.directory(permissions.currentActor(token), keyword, customerType, page, size));
    }

    @PostMapping
    public ApiResponse<CustomerDtos.Detail> create(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody CustomerDtos.CreateRequest request) {
        return ApiResponse.ok(CustomerDtos.Detail.of(
                customers.create(permissions.currentActor(token), request)));
    }

    @GetMapping("/{id}")
    public ApiResponse<CustomerDtos.Detail> get(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id) {
        return ApiResponse.ok(CustomerDtos.Detail.of(
                customers.get(permissions.currentActor(token), id)));
    }

    @PatchMapping("/{id}")
    public ApiResponse<CustomerDtos.Detail> patch(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestBody CustomerDtos.UpdateRequest request) {
        return ApiResponse.ok(CustomerDtos.Detail.of(
                customers.patch(permissions.currentActor(token), id, request)));
    }

    @GetMapping("/{id}/liaisons")
    public ApiResponse<PageResult<CustomerDtos.LiaisonItem>> liaisonPage(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(liaisons.page(permissions.currentActor(token), id, page, size));
    }

    @PostMapping("/{id}/liaisons")
    public ApiResponse<CustomerDtos.LiaisonItem> createLiaison(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestBody CustomerDtos.CustomerLiaisonCreateRequest request) {
        return ApiResponse.ok(liaisons.create(permissions.currentActor(token), id, request));
    }

    @GetMapping("/{id}/liaisons/{liaisonId}")
    public ApiResponse<CustomerDtos.LiaisonItem> getLiaison(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id, @PathVariable long liaisonId,
            @RequestParam(required = false) String positionSize) {
        Integer size = parsePositionSize(positionSize);
        return ApiResponse.ok(liaisons.get(permissions.currentActor(token), id, liaisonId, size));
    }

    private static Integer parsePositionSize(String raw) {
        if (raw == null) return null;
        try {
            return Integer.valueOf(raw.trim());
        } catch (NumberFormatException ex) {
            throw com.pandora.server.services.shared.BusinessException.invalid(
                    "positionSize", "positionSize 必须为 1 到 100 的整数");
        }
    }

    @PostMapping("/{id}/liaisons/{liaisonId}/review")
    public ApiResponse<CustomerDtos.LiaisonItem> reviewLiaison(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id, @PathVariable long liaisonId,
            @RequestBody CustomerDtos.CustomerLiaisonReviewRequest request) {
        return ApiResponse.ok(liaisons.review(permissions.currentActor(token), id, liaisonId,
                request));
    }

    @GetMapping("/{id}/users")
    public ApiResponse<PageResult<CustomerDtos.CustomerUserView>> userPage(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(users.page(permissions.currentActor(token), id, page, size));
    }

    @PostMapping("/{id}/users")
    public ApiResponse<CustomerDtos.CustomerUserView> createUser(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestBody CustomerDtos.CustomerUserCreateRequest request) {
        return ApiResponse.ok(users.create(permissions.currentActor(token), id, request));
    }

    @PutMapping("/{id}/users/{userId}")
    public ApiResponse<CustomerDtos.CustomerUserView> updateUser(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id, @PathVariable long userId,
            @RequestBody CustomerDtos.CustomerUserWrite request) {
        return ApiResponse.ok(users.update(permissions.currentActor(token), id, userId, request));
    }

    @DeleteMapping("/{id}/users/{userId}")
    public ApiResponse<Void> removeUser(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id, @PathVariable long userId) {
        users.remove(permissions.currentActor(token), id, userId);
        return ApiResponse.ok(null);
    }
}