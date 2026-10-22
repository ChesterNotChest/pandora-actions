package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.*;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/comments")
public class CommentController {
    private final PermissionService permissions;
    private final CommentService comments;
    public CommentController(PermissionService permissions, CommentService comments) {
        this.permissions = permissions; this.comments = comments;
    }
    @GetMapping
    public ApiResponse<PageResult<CommentView>> page(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam TargetType targetType, @RequestParam long targetId,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(comments.page(permissions.currentActor(token), targetType, targetId, page, size));
    }
    @PostMapping
    public ApiResponse<CommentView> create(@RequestHeader(value="Authorization", required=false) String token,
                                          @Valid @RequestBody CommentWrite request) {
        return ApiResponse.ok(comments.create(permissions.currentActor(token), request));
    }
    @DeleteMapping("/{commentId}")
    public ApiResponse<Void> delete(@RequestHeader(value="Authorization", required=false) String token,
                                    @PathVariable long commentId) {
        comments.delete(permissions.currentActor(token), commentId); return ApiResponse.ok(null);
    }
}
