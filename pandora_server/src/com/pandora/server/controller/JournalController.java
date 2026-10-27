package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.services.*;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.time.LocalDate;
import java.util.*;

@RestController @RequestMapping("/api/journals")
public class JournalController {
    private final PermissionService permissions;
    private final JournalService service;
    private final JournalReader reader;
    public JournalController(PermissionService permissions, JournalService service, JournalReader reader) {
        this.permissions=permissions; this.service=service; this.reader=reader;
    }
    @PutMapping("/daily")
    public ResponseEntity<ApiResponse<JournalSaveResult>> save(
            @RequestHeader(value="Authorization",required=false) String token,@Valid @RequestBody JournalWrite request) {
        return response(service.save(permissions.currentActor(token), request.creatorId(),
                request.date(), request.content(), request.initialTagIds()));
    }
    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<JournalSaveResult>> rewrite(
            @RequestHeader(value="Authorization",required=false) String token,@PathVariable long id,
            @Valid @RequestBody GoalWrite request) {
        return response(service.rewrite(permissions.currentActor(token),id,request.content()));
    }
    private ResponseEntity<ApiResponse<JournalSaveResult>> response(JournalSaveResult result) {
        // 原文已提交即保存成功；报告只是后台任务，accepted/IN_PROGRESS 不表示已生成。
        return ResponseEntity.ok(ApiResponse.ok(result));
    }
    @GetMapping("/{id}")
    public ApiResponse<JournalView> get(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) {
        return ApiResponse.ok(reader.get(permissions.currentActor(token),id));
    }
    @GetMapping
    public ApiResponse<PageResult<JournalView>> page(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam long creatorId,@RequestParam LocalDate start,@RequestParam LocalDate end,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(reader.page(permissions.currentActor(token),creatorId,start,end,page,size));
    }
    @GetMapping("/recent")
    public ApiResponse<PageResult<JournalView>> recent(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam long creatorId,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(reader.recent(permissions.currentActor(token),creatorId,page,size));
    }
    @GetMapping("/green-wall")
    public ApiResponse<List<JournalDayCount>> greenWall(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam LocalDate start,@RequestParam LocalDate end) {
        return ApiResponse.ok(reader.greenWall(permissions.currentActor(token),start,end));
    }
    /** 下级日志列表：只读、排除本人；日期缺省为最近十个业务日。 */
    @GetMapping("/subordinates")
    public ApiResponse<PageResult<JournalScopeView>> subordinates(
            @RequestHeader(value="Authorization",required=false) String token,
            @RequestParam(required=false) LocalDate start,@RequestParam(required=false) LocalDate end,
            @RequestParam(required=false) String creatorKeyword,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        var actor = permissions.currentActor(token);
        return ApiResponse.ok(creatorKeyword == null
                ? reader.subordinates(actor,start,end,page,size)
                : reader.subordinates(actor,start,end,creatorKeyword,page,size));
    }
}
