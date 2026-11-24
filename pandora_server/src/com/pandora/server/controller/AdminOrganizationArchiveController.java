package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.services.OrganizationArchiveReadService;
import com.pandora.server.services.PermissionService;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/admin")
public class AdminOrganizationArchiveController {
    private final OrganizationArchiveReadService archive;
    private final PermissionService permissions;
    public AdminOrganizationArchiveController(OrganizationArchiveReadService archive, PermissionService permissions) {
        this.archive = archive; this.permissions = permissions;
    }
    @GetMapping("/departments/archive")
    public ApiResponse<PageResult<DepartmentSummary>> departments(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(archive.departments(permissions.currentActor(token), page, size));
    }
    @GetMapping("/teams/archive")
    public ApiResponse<PageResult<TeamSummary>> teams(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam(defaultValue="0") int page, @RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(archive.teams(permissions.currentActor(token), page, size));
    }
}
