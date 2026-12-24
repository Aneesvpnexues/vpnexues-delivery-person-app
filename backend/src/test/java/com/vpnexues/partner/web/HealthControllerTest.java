package com.vpnexues.partner.web;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class HealthControllerTest {

    @Test
    void readinessReturnsMinimalReadyResponseWhenDatabaseIsAvailable() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject("SELECT 1", Integer.class)).thenReturn(1);
        HealthController controller = new HealthController(jdbc);

        var response = controller.ready();

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals(java.util.Map.of("status", "ready"), response.getBody());
    }

    @Test
    void readinessReturnsUnavailableWithoutDatabaseDetailsWhenDatabaseIsDown() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject("SELECT 1", Integer.class))
                .thenThrow(new org.springframework.dao.DataAccessResourceFailureException("database unavailable"));
        HealthController controller = new HealthController(jdbc);

        var response = controller.ready();

        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, response.getStatusCode());
        assertEquals(java.util.Map.of("status", "unavailable"), response.getBody());
    }
}
