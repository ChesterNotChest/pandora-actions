package com.pandora.server.requests;

import jakarta.validation.constraints.*;
import java.time.LocalDate;

public record JournalWrite(@NotNull @Positive Long creatorId, @NotNull LocalDate date,
                           @NotBlank String content) { }
