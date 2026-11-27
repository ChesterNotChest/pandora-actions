package com.pandora.server.tests.shared;

import com.pandora.server.services.shared.OrganizationSchemaReadiness;
import com.pandora.server.repositories.shared.SchemaFactsRepository;
import org.springframework.jdbc.core.JdbcTemplate;
import org.junit.jupiter.api.Test;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.assertj.core.api.Assertions.*;
public class OrganizationSchemaReadinessTest {
    @Test void legacyOrIncompleteSchemaFailsClosed(){
        var db=mock(JdbcTemplate.class);var readiness=new OrganizationSchemaReadiness(new SchemaFactsRepository(db));
        when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(1L);
        assertThatThrownBy(readiness::afterPropertiesSet).isInstanceOf(IllegalStateException.class).hasMessageContaining("Legacy");
        when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(0L,0L);
        assertThatThrownBy(readiness::afterPropertiesSet).isInstanceOf(IllegalStateException.class).hasMessageContaining("not completed");
    }
    @Test void completeSchemaOnlyReadsChecks(){
        var db=mock(JdbcTemplate.class);when(db.queryForObject(anyString(),eq(Long.class))).thenReturn(0L,1L,4L,0L);
        new OrganizationSchemaReadiness(new SchemaFactsRepository(db)).afterPropertiesSet();
        verify(db,times(4)).queryForObject(anyString(),eq(Long.class));verifyNoMoreInteractions(db);
    }
}
