package com.pandora.server.controller;
import com.pandora.server.services.*;
import com.pandora.server.requests.*;
import com.pandora.server.requests.NotificationDtos.*;
import io.swagger.v3.oas.annotations.headers.Header;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.web.bind.annotation.*;
@RestController @RequestMapping("/api/notifications")
public class NotificationController {
    private final PermissionService permissions;
    private final TaskNotificationService service;
    public NotificationController(PermissionService permissions,TaskNotificationService service) { this.permissions=permissions;this.service=service; }
    private long actor(String token) { return permissions.currentActor(token).id(); }

    /**
     * 本人通知分页。授权、当前可见关系、筛选、排序和 total 全部完成后才由
     * {@link NotificationConditionalGetFilter} 对实际响应正文计算强 ETag；因此
     * 401/403 不会进入条件匹配，账号或可见范围变化会得到新 ETag 和 200 正文。
     */
    @ApiResponses({
            @io.swagger.v3.oas.annotations.responses.ApiResponse(responseCode = "200", description = "OK", headers = {
                    @Header(name = "ETag", description = "当前通知分页表示的强 ETag", schema = @Schema(type = "string")),
                    @Header(name = "Cache-Control", description = "private, no-cache", schema = @Schema(type = "string")),
                    @Header(name = "Vary", description = "Authorization", schema = @Schema(type = "string"))
            }),
            @io.swagger.v3.oas.annotations.responses.ApiResponse(responseCode = "304", description = "Not Modified，If-None-Match 匹配且无正文",
                    content = @Content,
                    headers = @Header(name = "ETag", description = "当前通知分页表示的强 ETag", schema = @Schema(type = "string")))
    })
    @GetMapping public ApiResponse<PageResult<Summary>> page(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size,
            @RequestParam(defaultValue="ALL") InboxFilter filter,
            @RequestParam(defaultValue="ALL") EventCategory category,
            @RequestHeader(value="If-None-Match",required=false) String ifNoneMatch,
            HttpServletResponse response) {
        PageResult<Summary> result = service.page(actor(token),page,size,filter,category);
        // 私有缓存仍需回源校验；Vary 防止共享缓存把某个凭据的表示复用于其他账号。
        // addHeader 保留外层已有的 Vary 值，不覆盖多值响应头。
        response.setHeader(HttpHeaders.CACHE_CONTROL,
                CacheControl.noCache().cachePrivate().getHeaderValue());
        response.addHeader(HttpHeaders.VARY, HttpHeaders.AUTHORIZATION);
        return ApiResponse.ok(result);
    }
    @GetMapping("/unread-count") public ApiResponse<Unread> unread(@RequestHeader(value="Authorization",required=false) String token) { return ApiResponse.ok(service.unread(actor(token))); }
    @GetMapping("/{id}") public ApiResponse<Detail> detail(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.detail(actor(token),id)); }
    @PutMapping("/{id}/read") public ApiResponse<Read> read(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.read(actor(token),id)); }
    @PutMapping("/{id}/unread") public ApiResponse<Read> markUnread(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.markUnread(actor(token),id)); }
    @DeleteMapping("/{id}") public ApiResponse<Unread> delete(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.delete(actor(token),id)); }
}
