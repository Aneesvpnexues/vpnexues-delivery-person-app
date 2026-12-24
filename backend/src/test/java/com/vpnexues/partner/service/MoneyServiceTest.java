package com.vpnexues.partner.service;

import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.common.Crypto;
import com.vpnexues.partner.common.Db;
import com.vpnexues.partner.config.AppProperties;
import com.vpnexues.partner.security.CurrentUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MoneyServiceTest {
    private static final String PARTNER_ID = "22222222-2222-4222-8222-222222222222";
    private static final String IST_DAY_START =
            "date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata'";
    private static final String YESTERDAY_START =
            "created_at >= (date_trunc('day', now() AT TIME ZONE 'Asia/Kolkata') - interval '1 day') AT TIME ZONE 'Asia/Kolkata'";
    private static final String YESTERDAY_END = "created_at < " + IST_DAY_START;

    @Mock
    private Db db;
    @Mock
    private Crypto crypto;
    @Mock
    private CurrentUser current;
    @Mock
    private AppProperties props;

    private MoneyService service;

    @BeforeEach
    void setUp() {
        service = new MoneyService(db, crypto, current, props);
    }

    private void stubEarningsQueries() {
        when(current.partnerId()).thenReturn(PARTNER_ID);
        when(db.one(anyString(), any(Object[].class))).thenReturn(
                Map.<String, Object>of("netPaise", 0L),
                Map.<String, Object>of("paise", 0L),
                Map.<String, Object>of("at", "2026-12-28T18:00:00Z"));
        when(db.query(anyString(), any(Object[].class))).thenReturn(List.of());
    }

    @Test
    void supportsTodayYesterdayWeekMonthAndYear() {
        stubEarningsQueries();
        for (String range : List.of("today", "yesterday", "week", "month", "year")) {
            Map<String, Object> out = service.earnings(range);
            assertEquals(range, out.get("range"));
            assertTrue(out.containsKey("byHour"));
        }
    }

    @Test
    void yesterdayUsesBoundedIstDayWindowForTotalsAndByHour() {
        stubEarningsQueries();
        service.earnings("yesterday");

        ArgumentCaptor<String> oneSql = ArgumentCaptor.forClass(String.class);
        verify(db, times(3)).one(oneSql.capture(), any(Object[].class));
        String totals = oneSql.getAllValues().stream()
                .filter(sql -> sql.contains("AS net_paise"))
                .findFirst()
                .orElseThrow();
        assertTrue(totals.contains(YESTERDAY_START), totals);
        assertTrue(totals.contains(YESTERDAY_END), totals);

        ArgumentCaptor<String> hourSql = ArgumentCaptor.forClass(String.class);
        verify(db).query(hourSql.capture(), any(Object[].class));
        assertTrue(hourSql.getValue().contains(YESTERDAY_START), hourSql.getValue());
        assertTrue(hourSql.getValue().contains(YESTERDAY_END), hourSql.getValue());
    }

    @Test
    void byHourGraphFollowsTheSelectedRange() {
        stubEarningsQueries();
        service.earnings("week");

        ArgumentCaptor<String> hourSql = ArgumentCaptor.forClass(String.class);
        verify(db).query(hourSql.capture(), any(Object[].class));
        String sql = hourSql.getValue();
        assertTrue(sql.contains("created_at >= date_trunc('week', now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata'"), sql);
        assertFalse(sql.contains("created_at >= date_trunc('day'"), sql);
    }

    @Test
    void rejectsUnknownRange() {
        ApiException error = assertThrows(ApiException.class, () -> service.earnings("decade"));
        assertEquals("INVALID_RANGE", error.code());
    }
}
