package com.pandora.server.requests;

import com.pandora.server.schema.Tag;

public record TagView(long tagId, String content, String colorTagHex) {
    public static TagView of(Tag tag) { return new TagView(tag.getId(), tag.getContent(), tag.getColorTagHex()); }
}
