package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.services.EmployeeContractService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.shared.oss.OssStorage;
import org.springframework.http.CacheControl;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.mvc.method.annotation.StreamingResponseBody;

import java.nio.charset.StandardCharsets;

/**
 * 劳动合同 HTTP 入口。
 *
 * <p>所有端点只接受管理员；下载直接流式输出 PDF，不套统一 JSON 包装，也不返回
 * OSS Key、签名或 Bucket 信息。APP 与 Web 共用同一后台资格核验。
 */
@RestController
@RequestMapping("/api")
public class EmployeeContractController {

    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final PermissionService permissions;
    private final EmployeeContractService contracts;

    public EmployeeContractController(PermissionService permissions,
                                      EmployeeContractService contracts) {
        this.permissions = permissions;
        this.contracts = contracts;
    }

    @GetMapping("/users/{userId}/employee-contracts")
    public ApiResponse<EmployeeContractDtos.Page> page(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.page(actor, userId, page, size));
    }

    @GetMapping("/users/{userId}/employee-contracts/{contractId}")
    public ApiResponse<EmployeeContractDtos.Item> detail(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @PathVariable long contractId) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.detail(actor, userId, contractId));
    }

    @PostMapping(value = "/users/{userId}/employee-contract-uploads",
            consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<EmployeeContractDtos.UploadReceipt> upload(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @RequestPart("file") MultipartFile file) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.upload(actor, userId, file));
    }

    @PostMapping("/users/{userId}/employee-contracts")
    public ApiResponse<EmployeeContractDtos.Item> create(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @RequestBody EmployeeContractDtos.CreateRequest request) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.create(actor, userId, request));
    }

    @PostMapping("/users/{userId}/employee-contracts/{contractId}/disable")
    public ApiResponse<EmployeeContractDtos.DisableResult> disable(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @PathVariable long contractId) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.disable(actor, userId, contractId));
    }

    @GetMapping("/users/{userId}/employee-contracts/{contractId}/attachment")
    public ResponseEntity<StreamingResponseBody> attachment(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long userId,
            @PathVariable long contractId) {
        UserFact actor = permissions.currentActor(token);
        EmployeeContractService.DownloadFile file = contracts.openAttachment(actor, userId, contractId);
        StreamingResponseBody body = output -> {
            try (OssStorage.StoredObject object = file.object()) {
                object.content().transferTo(output);
            }
        };
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        ContentDisposition.attachment()
                                .filename(file.fileName(), StandardCharsets.UTF_8)
                                .build().toString())
                .contentType(MediaType.APPLICATION_PDF)
                .cacheControl(CacheControl.noStore().cachePrivate())
                .body(body);
    }

    @PostMapping("/employee-contracts/expiry-reminders/query")
    public ApiResponse<EmployeeContractDtos.ReminderResponse> reminders(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestBody(required = false) EmployeeContractDtos.ReminderQuery query) {
        UserFact actor = permissions.currentActor(token);
        return ApiResponse.ok(contracts.reminders(actor, query == null ? null : query.userIds()));
    }
}
