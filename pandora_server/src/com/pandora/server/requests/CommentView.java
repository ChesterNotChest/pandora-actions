package com.pandora.server.requests;

import java.time.Instant;

public record CommentView(long commentId, String comment, long creatorId, String authorName,
                          Instant createdAt, boolean canDelete) { }
