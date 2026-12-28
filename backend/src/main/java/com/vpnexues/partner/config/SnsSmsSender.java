package com.vpnexues.partner.config;

import com.vpnexues.partner.service.SmsDeliveryException;
import com.vpnexues.partner.service.SmsSender;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import software.amazon.awssdk.services.sns.SnsClient;
import software.amazon.awssdk.services.sns.model.MessageAttributeValue;
import software.amazon.awssdk.services.sns.model.PublishRequest;

import java.util.Map;

/** AWS SDK v2 SNS direct-to-phone sender; credentials use the default provider chain. */
public final class SnsSmsSender implements SmsSender {
    private static final Logger log = LoggerFactory.getLogger(SnsSmsSender.class);
    private final SnsClient sns;
    private final String senderId;

    public SnsSmsSender(SnsClient sns, String senderId) {
        this.sns = sns;
        this.senderId = senderId == null ? "" : senderId.trim();
    }

    @Override
    public void send(String e164Phone, String message) {
        if (e164Phone == null || !e164Phone.matches("^\\+[1-9]\\d{7,14}$")) {
            throw new SmsDeliveryException("Invalid international phone destination");
        }
        try {
            var request = PublishRequest.builder()
                    .phoneNumber(e164Phone)
                    .message(message)
                    .messageAttributes(attributes())
                    .build();
            sns.publish(request);
        } catch (RuntimeException e) {
            // Never log message bodies, destinations, credentials, or provider response details.
            log.warn("SMS provider rejected a message ({}).", e.getClass().getSimpleName());
            throw new SmsDeliveryException("SMS delivery failed", e);
        }
    }

    private Map<String, MessageAttributeValue> attributes() {
        var attributes = new java.util.HashMap<String, MessageAttributeValue>();
        attributes.put("AWS.SNS.SMS.SMSType", MessageAttributeValue.builder()
                .dataType("String").stringValue("Transactional").build());
        if (!senderId.isBlank()) {
            attributes.put("AWS.SNS.SMS.SenderID", MessageAttributeValue.builder()
                    .dataType("String").stringValue(senderId).build());
        }
        return attributes;
    }
}
