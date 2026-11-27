package com.pandora.server.schema;

import jakarta.persistence.*;
import com.pandora.server.schema.Tag;

@Entity
@Table(name = "tag")
public class Tag {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "tag_id") private Long id;
    @Column(nullable = false, columnDefinition = "LONGTEXT") private String content;
    @Column(name = "color_tag_HEX", nullable = false, length = 7) private String colorTagHex;
    @Column(nullable = false) private boolean disabled;
    protected Tag() { }
    public Tag(String content, String color) { edit(content, color); }
    public Long getId() { return id; }
    public String getContent() { return content; }
    public String getColorTagHex() { return colorTagHex; }
    public boolean isDisabled() { return disabled; }
    public void edit(String content, String color) { this.content = content; this.colorTagHex = color; }
    public void disable() { disabled = true; }
}
