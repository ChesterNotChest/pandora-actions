package com.pandora.server.controller;

import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import jakarta.servlet.http.HttpServletRequest;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.http.HttpHeaders;
import org.springframework.stereotype.Component;

/** Authenticates on every request; index entries never substitute for current access. */
@Component
@org.springframework.context.annotation.Lazy
class ConditionalReadGate {
    record Context(ConditionalRepresentationIndex.Key key, Map<String, Long> before, boolean notification) {}
    private final ConditionalRepresentationIndex index = new ConditionalRepresentationIndex(1024);
    private final ConditionalReadRevisions revisions;
    private final PermissionService permissions;
    private final TaskPermission taskPermission;
    private final TaskOrganizationFacts organization;

    ConditionalReadGate(ConditionalReadRevisions revisions, PermissionService permissions,
                        TaskPermission taskPermission, TaskOrganizationFacts organization) {
        this.revisions = revisions;
        this.permissions = permissions;
        this.taskPermission = taskPermission;
        this.organization = organization;
    }

    Context begin(HttpServletRequest request) {
        String authorization = request.getHeader(HttpHeaders.AUTHORIZATION);
        var actor = permissions.currentActor(authorization);
        String path = request.getRequestURI().substring(request.getContextPath().length());
        boolean notification = "/api/notifications".equals(path);
        if (!notification) {
            String[] target = request.getParameterValues("associatedUserId");
            if (target != null) {
                if (target.length != 1) throw new IllegalArgumentException("ambiguous target");
                long person = Long.parseLong(target[0]);
                if (organization.findPerson(person).filter(TaskOrganizationFacts.Person::active).isEmpty()
                        || !taskPermission.canViewPersonCalendar(actor.id(), person)) {
                    throw new IllegalArgumentException("current person access denied");
                }
            }
            // Re-evaluate current collection scope even when an index entry exists.
            taskPermission.viewScope(actor.id());
        }
        var key = new ConditionalRepresentationIndex.Key(actor.id() + ":" + hash(authorization), path, query(request));
        return new Context(key, vector(notification), notification);
    }

    ConditionalRepresentationIndex.Entry find(Context context, Instant now) {
        return index.find(context.key(), context.before(), now);
    }

    void record(Context context, String etag, Instant now) {
        index.record(context.key(), context.before(), vector(context.notification()), etag, null, now);
    }

    private Map<String, Long> vector(boolean notification) {
        var all = revisions.snapshot();
        return notification
                ? Map.of("tasks", all.get("tasks"), "notifications", all.get("notifications"), "authorization", all.get("authorization"))
                : Map.of("tasks", all.get("tasks"), "authorization", all.get("authorization"));
    }

    private static String query(HttpServletRequest request) {
        StringBuilder result = new StringBuilder();
        new TreeMap<>(request.getParameterMap()).forEach((name, values) -> {
            part(result, name);
            result.append(values.length).append(':');
            for (String value : values) part(result, value);
        });
        return result.toString();
    }
    private static void part(StringBuilder out, String text) {
        out.append(text.length()).append(':').append(text);
    }
    private static String hash(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest((value == null ? "" : value).getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException impossible) { throw new IllegalStateException(impossible); }
    }
}
