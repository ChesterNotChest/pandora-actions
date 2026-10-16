package com.pandora.server.requests;

import com.pandora.server.schema.GoalState;
import java.time.Instant;

public record GoalView(long id, String content, long creatorId, Instant editedAt, GoalState state) {}
