package com.pandora.server.tests.SecurityTest;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.sql.PreparedStatement;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Shared HTTP and isolated-database fixtures for the security test suite. */
abstract class SecuritySupport {
    @Autowired protected MockMvc mvc;
    @Autowired protected ObjectMapper json;
    @Autowired protected JdbcTemplate jdbc;

    protected record R(int status, JsonNode body, MvcResult raw) {
        JsonNode data() { return body == null ? null : body.path("data"); }
        String text() { return raw == null ? "" : new String(raw.getResponse().getContentAsByteArray(), StandardCharsets.UTF_8); }
    }

    protected R perform(org.springframework.test.web.servlet.RequestBuilder request) throws Exception {
        MvcResult result = mvc.perform(request).andReturn();
        int status = result.getResponse().getStatus();
        String content = new String(result.getResponse().getContentAsByteArray(), StandardCharsets.UTF_8);
        String contentType = result.getResponse().getContentType();
        JsonNode body = content.isBlank() || contentType == null || !contentType.contains("json")
                ? null : json.readTree(content);
        return new R(status, body, result);
    }

    protected String bearer(String token) {
        return token == null ? null : (token.startsWith("Bearer ") ? token : "Bearer " + token);
    }

    protected String unique(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().replace("-", "").substring(0, 10);
    }

    protected long insert(String sql, Object... args) {
        KeyHolder keys = new GeneratedKeyHolder();
        jdbc.update(con -> {
            PreparedStatement ps = con.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS);
            for (int i = 0; i < args.length; i++) ps.setObject(i + 1, args[i]);
            return ps;
        }, keys);
        return keys.getKey().longValue();
    }

    protected long insertTask(long creatorId, long responsibleId, int deptId, String name, String status) {
        return insert("insert into task(name,detail,creator_id,department_id,responsible_user_id,"
                + "start_time,end_time,effective_end_time,all_day,created_time,disabled) "
                + "values(?,'fixture',?,?,?,now(3),date_add(now(3), interval 1 day),"
                + "date_add(now(3), interval 1 day),?,0,now(3),0)",
                name, creatorId, deptId, responsibleId, status);
    }

    protected void insertTaskUser(long taskId, long userId) {
        jdbc.update("insert into task_user(task_id,user_id,disabled) values(?,?,0)", taskId, userId);
    }

    protected long insertJournal(long creatorId, String content) {
        return insert("insert into journal(content,creator_id,business_date,disabled) values(?,?,current_date,0)",
                content, creatorId);
    }

    protected long insertNotification(long recipientId, long taskId, long actorId, String title) {
        long eventId = insert("insert into notification(event_type,target_id,target_type,occurred_at,"
                + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,"
                + "task_revision,resolution_state,created_at) values('TASK_CONTENT_UPDATED',?,'TASK',now(3),?,"
                + "'actor',?,'summary','task',1,'NOT_REQUIRED',now(3))",
                taskId, actorId, title);
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at,read_at) "
                + "values(?,?,now(3),null)", eventId, recipientId);
        return eventId;
    }

    protected int deptOf(long userId) {
        Integer dept = jdbc.queryForObject("select department_id from app_user where user_id=?", Integer.class, userId);
        if (dept == null) throw new IllegalStateException("user has no department: " + userId);
        return dept;
    }

    protected List<Long> ids(String sql, Object... args) {
        return new ArrayList<>(jdbc.queryForList(sql, Long.class, args));
    }
}
