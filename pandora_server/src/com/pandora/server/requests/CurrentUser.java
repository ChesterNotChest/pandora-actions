package com.pandora.server.requests;

import com.pandora.server.schema.Role;

public record CurrentUser(long id, String name, Role role) { }
