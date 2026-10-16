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
    private final AuthService auth;
    private final JournalService service;
    private final JournalReader reader;
    public JournalController(AuthService auth, JournalService service, JournalReader reader) {
        this.auth=auth; this.service=service; this.reader=reader;
    }
    @PutMapping("/daily")
    public ResponseEntity<ApiResponse<JournalSaveResult>> save(
            @RequestHeader(value="Authorization",required=false) String token,@Valid @RequestBody JournalWrite request) {
        return response(service.save(auth.authenticate(token,false),request.creatorId(),request.date(),request.content()));
    }
    @PutMapping("/{id}")
    public ResponseEntity<ApiResponse<JournalSaveResult>> rewrite(
            @RequestHeader(value="Authorization",required=false) String token,@PathVariable long id,
            @Valid @RequestBody GoalWrite request) {
        return response(service.rewrite(auth.authenticate(token,false),id,request.content()));
    }
    private ResponseEntity<ApiResponse<JournalSaveResult>> response(JournalSaveResult result) {
        var generation=result.generation();
        ApiResponse<JournalSaveResult> body=generation.success() ? ApiResponse.ok(result)
                : new ApiResponse<>(false,result,new ApiResponse.ApiError(generation.code(),
                    "日志已保存，报告生成未成功",Map.of()));
        return ResponseEntity.status(generation.status()).body(body);
    }
    @GetMapping("/{id}")
    public ApiResponse<JournalView> get(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long id) {
        return ApiResponse.ok(reader.get(auth.authenticate(token,false),id));
    }
    @GetMapping
    public ApiResponse<PageResult<JournalView>> page(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam long creatorId,@RequestParam LocalDate start,@RequestParam LocalDate end,
            @RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(reader.page(auth.authenticate(token,false),creatorId,start,end,page,size));
    }
    @GetMapping("/recent")
    public ApiResponse<PageResult<JournalView>> recent(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam long creatorId,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(reader.recent(auth.authenticate(token,false),creatorId,page,size));
    }
    @GetMapping("/green-wall")
    public ApiResponse<List<JournalDayCount>> greenWall(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam LocalDate start,@RequestParam LocalDate end) {
        return ApiResponse.ok(reader.greenWall(auth.authenticate(token,false),start,end));
    }
}
