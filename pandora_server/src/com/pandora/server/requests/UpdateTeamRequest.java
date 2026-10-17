package com.pandora.server.requests;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.annotation.JsonSetter;
import com.fasterxml.jackson.annotation.Nulls;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** 修改团队名称与负责人；所属部门字段一旦出现（包括 null）即拒绝。 */
public class UpdateTeamRequest {
    @JsonProperty
    @NotBlank(message = "团队名不能为空")
    @Size(max = 64, message = "团队名不能超过 64 个字符")
    private String teamName;
    @JsonProperty
    private Long leaderId;
    @Schema(hidden = true)
    private Integer deptId;
    @JsonIgnore
    private boolean departmentSpecified;

    public UpdateTeamRequest() {}

    /** 服务内调用以 null 表示未提供部门字段；HTTP 使用 setter 记录字段出现。 */
    @JsonCreator(mode = JsonCreator.Mode.DISABLED)
    public UpdateTeamRequest(String teamName, Long leaderId, Integer deptId) {
        this.teamName = teamName;
        this.leaderId = leaderId;
        this.deptId = deptId;
        this.departmentSpecified = deptId != null;
    }

    @Schema(hidden = true)
    @JsonSetter(value = "deptId", nulls = Nulls.SET)
    public void setDeptId(Integer deptId) {
        this.deptId = deptId;
        this.departmentSpecified = true;
    }

    public String teamName() { return teamName; }
    public Long leaderId() { return leaderId; }
    public Integer deptId() { return deptId; }
    @JsonIgnore
    public boolean departmentSpecified() { return departmentSpecified; }
}
