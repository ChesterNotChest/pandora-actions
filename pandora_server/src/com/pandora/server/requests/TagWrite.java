package com.pandora.server.requests;

import jakarta.validation.constraints.NotNull;

public record TagWrite(@NotNull String content, @NotNull String colorTagHex) { }
