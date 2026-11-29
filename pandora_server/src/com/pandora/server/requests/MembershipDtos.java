package com.pandora.server.requests;

import java.time.Instant;

/** 会员定义目录的请求/响应形状；目录只对创始人开放。 */
public final class MembershipDtos {

    private MembershipDtos() {
    }

    public record Write(String name, String benefitsContent) {
    }

    public record View(long id, String name, String benefitsContent,
                       Instant createdAt, Instant updatedAt) {
    }
}