package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.services.*;
import org.springframework.web.bind.annotation.*;
import java.time.LocalDate;

@RestController @RequestMapping("/api/reports")
public class ReportController {
    private final AuthService auth;
    private final ReportStore reports;
    public ReportController(AuthService auth, ReportStore reports) { this.auth=auth; this.reports=reports; }
    @GetMapping
    public ApiResponse<ReportView> read(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam long holderId,@RequestParam LocalDate date) {
        return ApiResponse.ok(reports.read(auth.authenticate(token,false),holderId,date));
    }
}
