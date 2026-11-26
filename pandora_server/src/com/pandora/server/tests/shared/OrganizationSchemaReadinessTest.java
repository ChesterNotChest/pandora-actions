package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;
import com.pandora.server.services.OrganizationSchemaReadiness;
import org.springframework.jdbc.core.JdbcTemplate;
import org.junit.jupiter.api.Test;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.assertj.core.api.Assertions.*;
class OrganizationSchemaReadinessTest {
    @Test void legacyOrIncompleteSchemaFailsClosed(){
        var db=mock(JdbcTemplate.class);var readiness=new OrganizationSchemaReadiness(db);
        when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(1L);
        assertThatThrownBy(readiness::afterPropertiesSet).isInstanceOf(IllegalStateException.class).hasMessageContaining("Legacy");
        when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(0L,0L);
        assertThatThrownBy(readiness::afterPropertiesSet).isInstanceOf(IllegalStateException.class).hasMessageContaining("not completed");
    }
    @Test void completeSchemaOnlyReadsChecks(){
        var db=mock(JdbcTemplate.class);when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(0L,1L,4L,0L);
        new OrganizationSchemaReadiness(db).afterPropertiesSet();
        verify(db,times(4)).queryForObject(anyString(),eq(Long.class));verifyNoMoreInteractions(db);
    }
}
