package com.pandora.server.requests;

import com.pandora.server.schema.TargetType;
import jakarta.validation.constraints.*;

public record CommentWrite(@NotNull TargetType targetType, @Positive long targetId,
                           @NotNull String comment) { }
