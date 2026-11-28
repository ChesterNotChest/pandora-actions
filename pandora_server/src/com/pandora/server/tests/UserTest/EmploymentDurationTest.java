package com.pandora.server.tests.UserTest;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.EmploymentDuration;
import com.pandora.server.services.shared.BusinessDate;






import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.services.*;
import com.pandora.server.schema.*;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.*;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import tools.jackson.databind.json.JsonMapper;
import java.time.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public class EmploymentDurationTest {
    @Test void calendarDuration() {
        var zone = ZoneId.of("+08:00");
        assertEquals("1年0月0天", label("2024-02-29", "2025-02-28"));
        assertEquals("0年1月0天", label("2026-01-31", "2026-02-28"));
        assertEquals("0年1月1天", label("2026-01-31", "2026-03-01"));
        assertEquals("2年3月3天", label("2024-02-29", "2026-06-01"));
        assertEquals("3年11月30天", label("2024-02-29", "2028-02-28"));
        assertEquals("0年0月0天", label("2026-11-18", "2026-11-18"));
        assertEquals("0年0月0天", label("2026-11-19", "2026-11-18"));
        assertEquals("0年0月0天", EmploymentDuration.label(null, LocalDate.of(2026,11,18), zone));
        var instant = Instant.parse("2026-01-09T16:30:00Z");
        assertEquals("0年0月0天", EmploymentDuration.label(instant, LocalDate.of(2026,1,10),zone));
        assertEquals("0年0月1天", EmploymentDuration.label(instant, LocalDate.of(2026,1,10),ZoneOffset.UTC));
        assertEquals(0, UserService.employmentDays(instant, LocalDate.of(2026,1,10),zone));
        assertEquals(365, UserService.employmentDays(Instant.parse("2024-02-28T16:00:00Z"),LocalDate.of(2025,2,28),zone));
    }
    private String label(String start, String end) {
        var zone=ZoneId.of("+08:00");
        return EmploymentDuration.label(LocalDate.parse(start).atStartOfDay(zone).toInstant(),LocalDate.parse(end),zone);
    }
    @Test void detailContract() throws Exception {
        var users = new InMemoryUserRepository();
        var staff = users.saveWithPassword(new User("calendar-staff", "员工", Position.STAFF), "initial-password");
        ReflectionTestUtils.setField(staff, "createdAt", Instant.parse("2024-02-28T16:00:00Z"));
        var permissions = new PermissionService(new MatrixRolePermissions(), token -> staff.getId(), new UserFactsAdapter(users));
        var date = mock(BusinessDate.class);
        when(date.zone()).thenReturn(ZoneId.of("+08:00"));
        when(date.today()).thenReturn(LocalDate.of(2025,2,28));
        var service = new UserService(users,
                permissions,
                ignored -> {},
                new FakeUserAffiliationFacts(),
                ignored -> {},
                TestOrganizationPersonnel.service(users, ignored -> {}, ignored -> {}, new FakeUserDepartureRelations()),
                date);
        var actor = new PermissionEvaluator.UserFact(staff.getId(), Role.EMPLOYEE);
        assertEquals("1年0月0天", service.detail(actor,staff.getId()).employmentDuration());
        when(date.today()).thenReturn(LocalDate.of(2025,3,1));
        assertEquals("1年0月1天", service.detail(actor,staff.getId()).employmentDuration());
        assertEquals("1年0月1天",service.updateSelf(actor,new UserDtos.SelfUpdateRequest(null,"13800138000",null)).employmentDuration());
        var mapper=JsonMapper.builder().findAndAddModules();UserRequestJsonStrictness.configure(mapper);
        var mvc=MockMvcBuilders.standaloneSetup(new ProfileController(permissions,service))
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper))
                .setControllerAdvice(new GlobalExceptionHandler()).build();
        mvc.perform(put("/api/profile").contentType(MediaType.APPLICATION_JSON)
                .content("{\"phone\":\"13900139000\",\"employmentDuration\":\"99年\"}"))
                .andExpect(status().isBadRequest());
        assertEquals("13800138000", staff.getPhone());
        assertTrue(java.util.Arrays.stream(User.class.getDeclaredFields()).noneMatch(f -> f.getName().startsWith("employment")));
    }
}
