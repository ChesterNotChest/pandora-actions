package com.pandora.server.tests;

import com.pandora.server.adapters.*;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import org.junit.jupiter.api.Test;
import java.time.LocalDate;
import java.util.Set;
import static org.junit.jupiter.api.Assertions.*;

class UnavailableDependenciesTest {
    @Test void productionShellsAlwaysFailExplicitly() {
        var actors=new UnavailableCurrentActor();
        for (String token : new String[]{null,"","Bearer 1","Bearer ADMIN"}) {
            var error=assertThrows(BusinessException.class,()->actors.authenticatedId(token));
            assertEquals(401,error.status()); assertEquals("UNAUTHENTICATED",error.code());
        }
        var users=new UnavailableUserFacts();
        assertEquals(500,assertThrows(BusinessException.class,()->users.find(1)).status());
        assertEquals(500,assertThrows(BusinessException.class,()->users.idsWithRoles(Set.of(Role.EMPLOYEE))).status());
        var error=assertThrows(BusinessException.class,()->new UnavailableJournalReport()
                .generate(new JournalView(1,"原文",1,LocalDate.of(2026,10,17))));
        assertEquals(502,error.status()); assertEquals("AI_UPSTREAM_FAILED",error.code());
    }
}
