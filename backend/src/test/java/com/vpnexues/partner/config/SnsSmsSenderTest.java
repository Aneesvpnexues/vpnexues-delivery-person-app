package com.vpnexues.partner.config;

import com.vpnexues.partner.service.SmsDeliveryException;
import org.junit.jupiter.api.Test;
import software.amazon.awssdk.services.sns.SnsClient;
import software.amazon.awssdk.services.sns.model.PublishRequest;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class SnsSmsSenderTest {
    @Test
    void unconfiguredSenderFailsClosed() {
        SmsDeliveryException error = assertThrows(SmsDeliveryException.class,
                () -> new SmsProviderConfiguration().disabledSmsSender().send("+94771234567", "test"));
        assertEquals("SMS provider is not configured", error.getMessage());
    }

    @Test
    void snsAdapterPublishesValidatedInternationalDestination() {
        SnsClient sns = mock(SnsClient.class);
        when(sns.publish(any(PublishRequest.class))).thenReturn(null);
        SnsSmsSender sender = new SnsSmsSender(sns, "VPXAPP");

        sender.send("+447700900123", "Your code is 123456");

        var request = org.mockito.ArgumentCaptor.forClass(PublishRequest.class);
        verify(sns).publish(request.capture());
        assertEquals("+447700900123", request.getValue().phoneNumber());
        assertEquals("123456", request.getValue().message().replaceAll("\\D", ""));
        assertEquals("Transactional", request.getValue().messageAttributes().get("AWS.SNS.SMS.SMSType").stringValue());
    }

    @Test
    void snsAdapterRejectsInvalidDestinationBeforeProviderCall() {
        SnsClient sns = mock(SnsClient.class);
        SnsSmsSender sender = new SnsSmsSender(sns, "");
        assertThrows(SmsDeliveryException.class, () -> sender.send("+123", "message"));
    }
}
