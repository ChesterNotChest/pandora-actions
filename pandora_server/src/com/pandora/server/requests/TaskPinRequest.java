package com.pandora.server.requests;

import jakarta.validation.constraints.NotNull;

public record TaskPinRequest(@NotNull Boolean pinned) { }
