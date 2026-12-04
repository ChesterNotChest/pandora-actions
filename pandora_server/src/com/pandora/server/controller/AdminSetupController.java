package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.UserModule.AdminSetupService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Tag(name = "认证")
public class AdminSetupController {
    private final AdminSetupService setup;
    private final ClientAddress clientAddress;

    public AdminSetupController(AdminSetupService setup, ClientAddress clientAddress) {
        this.setup = setup;
        this.clientAddress = clientAddress;
    }

    @GetMapping("/api/admin/auth/setup")
    @Operation(operationId = "adminSetupStatus", summary = "查询管理端首次设置状态")
    public ResponseEntity<ApiResponse<SetupStatus>> status() {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(
                ApiResponse.ok(new SetupStatus(setup.pending())));
    }

    @PostMapping("/api/admin/auth/setup")
    @Operation(operationId = "registerAdministrator", summary = "使用部署设置码注册管理员")
    public ApiResponse<Void> register(@RequestBody AdminSetupService.Registration request,
                                      HttpServletRequest http) {
        setup.register(request, clientAddress.of(http));
        return ApiResponse.ok();
    }

    public record SetupStatus(boolean pending) {}
}
