-- Keep prior migrations immutable. Refuse existing active duplicate names instead
-- of choosing a survivor or rewriting users' labels and relationships.
ALTER TABLE comment MODIFY comment LONGTEXT NOT NULL;
ALTER TABLE tag MODIFY content LONGTEXT NOT NULL;
-- The SHA-256 key avoids a prefix index on the long name. Comparison is exact
-- after application strip(), including case. Disabled names may be reused.
ALTER TABLE tag
    ADD COLUMN active_name_hash BINARY(32)
        GENERATED ALWAYS AS (CASE WHEN disabled = FALSE THEN UNHEX(SHA2(content, 256)) ELSE NULL END) STORED,
    ADD CONSTRAINT uq_tag_active_name UNIQUE (active_name_hash);
