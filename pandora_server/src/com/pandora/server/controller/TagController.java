package com.pandora.server.controller;
import com.pandora.server.services.shared.ApiException;


import com.pandora.server.requests.*;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.*;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;
import java.io.IOException;
import java.io.InputStream;
import java.util.List;

@RestController
@RequestMapping("/api")
public class TagController {
    private final PermissionService permissions;
    private final TagService tags;
    public TagController(PermissionService permissions, TagService tags) { this.permissions = permissions; this.tags = tags; }
    @GetMapping("/tags")
    public ApiResponse<PageResult<TagView>> page(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        permissions.currentActor(token); return ApiResponse.ok(tags.page(page, size));
    }
    @PostMapping("/tags")
    public ApiResponse<TagView> create(@RequestHeader(value="Authorization", required=false) String token,
                                      @Valid @RequestBody TagWrite request) {
        return ApiResponse.ok(tags.create(permissions.currentActor(token), request));
    }
    @PutMapping("/tags/{tagId}")
    public ApiResponse<TagView> edit(@RequestHeader(value="Authorization", required=false) String token,
                                    @PathVariable long tagId, @Valid @RequestBody TagWrite request) {
        return ApiResponse.ok(tags.edit(permissions.currentActor(token), tagId, request));
    }
    @DeleteMapping("/tags/{tagId}")
    public ApiResponse<Void> delete(@RequestHeader(value="Authorization", required=false) String token, @PathVariable long tagId) {
        tags.delete(permissions.currentActor(token), tagId); return ApiResponse.ok(null);
    }
    @GetMapping("/targets/{targetType}/{targetId}/tags")
    public ApiResponse<List<TagView>> selected(@RequestHeader(value="Authorization", required=false) String token,
                                              @PathVariable TargetType targetType, @PathVariable long targetId) {
        return ApiResponse.ok(tags.selected(permissions.currentActor(token), targetType, targetId));
    }
    @PutMapping("/targets/{targetType}/{targetId}/tags/order")
    public ApiResponse<List<TagView>> reorder(@RequestHeader(value="Authorization", required=false) String token,
            @PathVariable TargetType targetType, @PathVariable long targetId,
            @RequestBody TagOrderRequest request) {
        return ApiResponse.ok(tags.reorder(permissions.currentActor(token), targetType, targetId, request.tagIds()));
    }

    public record TagOrderRequest(List<Long> tagIds) {}

    @GetMapping("/targets/{targetType}/{targetId}/tag-editable")
    public ApiResponse<Boolean> editable(@RequestHeader(value="Authorization", required=false) String token,
                                         @PathVariable TargetType targetType, @PathVariable long targetId) {
        return ApiResponse.ok(tags.editable(permissions.currentActor(token), targetType, targetId));
    }
    @PutMapping("/targets/{targetType}/{targetId}/tags/{tagId}")
    public ApiResponse<List<TagView>> add(@RequestHeader(value="Authorization", required=false) String token,
            @PathVariable TargetType targetType, @PathVariable long targetId, @PathVariable long tagId,
            HttpServletRequest request) throws IOException {
        rejectUnexpectedTaskBody(targetType, request);
        return ApiResponse.ok(tags.mark(permissions.currentActor(token), targetType, targetId, tagId, true));
    }
    @DeleteMapping("/targets/{targetType}/{targetId}/tags/{tagId}")
    public ApiResponse<List<TagView>> remove(@RequestHeader(value="Authorization", required=false) String token,
            @PathVariable TargetType targetType, @PathVariable long targetId, @PathVariable long tagId,
            HttpServletRequest request) throws IOException {
        rejectUnexpectedTaskBody(targetType, request);
        return ApiResponse.ok(tags.mark(permissions.currentActor(token), targetType, targetId, tagId, false));
    }

    private static void rejectUnexpectedTaskBody(TargetType targetType, HttpServletRequest request)
            throws IOException {
        if (targetType != TargetType.TASK) {
            return;
        }
        try (InputStream input = request.getInputStream()) {
            if (input.read() != -1) {
                throw ApiException.validation("body", "任务标签关联操作不接受请求体");
            }
        }
    }
}
