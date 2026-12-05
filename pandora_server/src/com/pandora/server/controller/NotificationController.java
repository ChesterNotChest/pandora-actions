package com.pandora.server.controller;
import com.pandora.server.services.*;
import com.pandora.server.requests.*;
import com.pandora.server.requests.NotificationDtos.*;
import org.springframework.web.bind.annotation.*;
@RestController @RequestMapping("/api/notifications")
public class NotificationController {
    private final PermissionService permissions;
    private final TaskNotificationService service;
    public NotificationController(PermissionService permissions,TaskNotificationService service) { this.permissions=permissions;this.service=service; }
    private long actor(String token) { return permissions.currentActor(token).id(); }
    @GetMapping public ApiResponse<PageResult<Summary>> page(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size,
            @RequestParam(defaultValue="ALL") InboxFilter filter,
            @RequestParam(defaultValue="ALL") EventCategory category,
            @RequestHeader(value="If-None-Match",required=false) String ifNoneMatch) { return ApiResponse.ok(service.page(actor(token),page,size,filter,category)); }
    @GetMapping("/unread-count") public ApiResponse<Unread> unread(@RequestHeader(value="Authorization",required=false) String token) { return ApiResponse.ok(service.unread(actor(token))); }
    @GetMapping("/{id}") public ApiResponse<Detail> detail(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.detail(actor(token),id)); }
    @PutMapping("/{id}/read") public ApiResponse<Read> read(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.read(actor(token),id)); }
    @PutMapping("/{id}/unread") public ApiResponse<Read> markUnread(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.markUnread(actor(token),id)); }
    @DeleteMapping("/{id}") public ApiResponse<Unread> delete(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) { return ApiResponse.ok(service.delete(actor(token),id)); }
}
