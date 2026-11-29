package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.MembershipService;
import com.pandora.server.services.PermissionService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** 会员定义目录；仅创始人矩阵可读写。 */
@RestController
@RequestMapping("/api/memberships")
public class MembershipController {

    private final PermissionService permissions;
    private final MembershipService memberships;

    public MembershipController(PermissionService permissions, MembershipService memberships) {
        this.permissions = permissions;
        this.memberships = memberships;
    }

    @GetMapping
    public ApiResponse<PageResult<MembershipDtos.View>> page(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(memberships.page(permissions.currentActor(token), page, size));
    }

    @PostMapping
    public ApiResponse<MembershipDtos.View> create(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody MembershipDtos.Write request) {
        return ApiResponse.ok(memberships.create(permissions.currentActor(token), request));
    }

    @PatchMapping("/{id}")
    public ApiResponse<MembershipDtos.View> update(
            @RequestHeader(value = "Authorization", required = false) String token,
            @PathVariable long id,
            @RequestBody MembershipDtos.Write request) {
        return ApiResponse.ok(memberships.update(permissions.currentActor(token), id, request));
    }
}