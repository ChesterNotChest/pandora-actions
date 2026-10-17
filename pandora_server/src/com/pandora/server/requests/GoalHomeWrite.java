package com.pandora.server.requests;

import jakarta.validation.constraints.*;
import java.util.List;

public record GoalHomeWrite(@NotNull @PositiveOrZero Long revision,
                            @NotNull @Size(max = 10) List<@NotNull @Positive Long> goalIds) {}
