package com.pandora.server.requests;

import com.pandora.server.schema.Role;
import java.time.Instant;

public record LoginResult(String token, Instant expiresAt, long userId, Role role) {
    @Override public String toString() { return "LoginResult[凭据已隐藏]"; }
}
