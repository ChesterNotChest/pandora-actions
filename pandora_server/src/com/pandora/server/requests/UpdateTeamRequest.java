package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record UpdateTeamRequest(@NotBlank @Size(max=64) String teamName) {}
