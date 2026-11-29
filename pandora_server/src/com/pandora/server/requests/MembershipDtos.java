package com.pandora.server.requests;

import io.swagger.v3.oas.annotations.media.Schema;

import java.time.Instant;

/** 会员定义目录的请求/响应形状；目录只对创始人开放。 */
public final class MembershipDtos {

    private MembershipDtos() {
    }

    @Schema(name = "MembershipWriteRequest")
    public record Write(
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 64,
                    description = "trim 后必填，最多 64 个 Unicode 码点")
            String name,
            @Schema(requiredMode = Schema.RequiredMode.REQUIRED, maxLength = 4000,
                    description = "trim 后必填，最多 4000 个 Unicode 码点")
            String benefitsContent) {
    }

    @Schema(name = "MembershipView")
    public record View(long id, String name, String benefitsContent,
                       Instant createdAt, Instant updatedAt) {
    }
}
