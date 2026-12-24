package com.vpnexues.partner;

import com.vpnexues.partner.service.SmsDeliveryException;
import com.vpnexues.partner.service.SmsSender;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Test-only in-memory SMS transport. It never contacts a provider or sends a real SMS. */
@TestConfiguration(proxyBeanMethods = false)
public class SmsTestConfiguration {
    @Bean
    @Primary
    RecordingSmsSender recordingSmsSender() {
        return new RecordingSmsSender();
    }

    public static final class RecordingSmsSender implements SmsSender {
        private static final Pattern CODE = Pattern.compile("\\b(\\d{6})\\b");
        private final AtomicReference<String> lastCode = new AtomicReference<>();
        private final AtomicBoolean fail = new AtomicBoolean();

        @Override
        public void send(String phone, String message) {
            if (fail.get()) throw new SmsDeliveryException("simulated test transport failure");
            Matcher matcher = CODE.matcher(message);
            if (!matcher.find()) throw new AssertionError("Test SMS did not contain a six-digit code");
            lastCode.set(matcher.group(1));
        }

        public String lastCode() { return lastCode.get(); }
        public void fail(boolean shouldFail) { fail.set(shouldFail); }
    }
}
