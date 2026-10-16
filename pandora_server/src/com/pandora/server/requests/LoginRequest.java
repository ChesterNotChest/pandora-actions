package com.pandora.server.requests;

import jakarta.validation.constraints.*;

/** 用户 id 是本轮登录标识；电话不会自动成为登录名。 */
public record LoginRequest(@NotNull @Positive Long userId,
                           @NotEmpty @Size(max = 1024) char[] password) {
    @Override public String toString() { return "LoginRequest[凭据已隐藏]"; }
}
