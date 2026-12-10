package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CustomerImportDtos.*;
import com.pandora.server.services.CustomerModule.CustomerImportService;
import com.pandora.server.services.PermissionService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/customers/import")
public class CustomerImportController {
    private final PermissionService permissions;
    private final CustomerImportService imports;

    public CustomerImportController(PermissionService permissions, CustomerImportService imports) {
        this.permissions = permissions;
        this.imports = imports;
    }

    @PostMapping("/preview")
    public ApiResponse<CustomerImportPreview> preview(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody CustomerImportRequest request) {
        return ApiResponse.ok(imports.preview(permissions.currentActor(token), request));
    }

    @PostMapping
    public ApiResponse<CustomerImportResult> commit(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody CustomerImportRequest request) {
        return ApiResponse.ok(imports.commit(permissions.currentActor(token), request));
    }
}
