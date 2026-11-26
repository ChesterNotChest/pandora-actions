package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class TestDatabaseFixturesMigrationNameTest {
    @Test
    void defaultsToLegacyFixtureWhenUnset() {
        assertEquals("pandora_test_case_migration", TestDatabaseFixtures.migrationDatabaseName(null));
        assertEquals("pandora_test_case_migration", TestDatabaseFixtures.migrationDatabaseName("  "));
    }

    @Test
    void acceptsFormalMigrationFixture() {
        assertEquals("pandora_test_formal_case_migration",
                TestDatabaseFixtures.migrationDatabaseName("pandora_test_formal_case_migration"));
    }

    @Test
    void rejectsUnsafeOrNonTestNames() {
        for (String name : new String[]{
                "pandora", "pandora_prod", "pandora_test_", "pandora_test_formal;drop",
                "pandora_test_formal-case", "pandora_test_formal`", "pandora_test_formal\n"}) {
            assertThrows(IllegalStateException.class,
                    () -> TestDatabaseFixtures.migrationDatabaseName(name), name);
        }
    }
}
