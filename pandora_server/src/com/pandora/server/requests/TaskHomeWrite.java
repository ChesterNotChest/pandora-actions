package com.pandora.server.requests;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;

import java.util.List;

public record TaskHomeWrite(
        @NotNull @PositiveOrZero Long revision,
        @NotNull @Size(max = 10) List<@Valid @NotNull Entry> entries) {
    public record Entry(@NotNull @Positive Long taskId, boolean displayed) {}
}
