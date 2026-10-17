package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;

public record GoalWrite(@NotBlank String content) {}
