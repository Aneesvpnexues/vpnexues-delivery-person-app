package com.vpnexues.partner.config;

import com.vpnexues.partner.service.SmsSender;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.sns.SnsClient;

@Configuration
public class SmsProviderConfiguration {
    @Bean(destroyMethod = "close")
    @ConditionalOnProperty(name = "app.sms.provider", havingValue = "sns")
    SnsClient snsClient(@Value("${app.sms.aws-region}") String region) {
        return SnsClient.builder().region(Region.of(region)).build();
    }

    @Bean
    @ConditionalOnProperty(name = "app.sms.provider", havingValue = "sns")
    SmsSender snsSmsSender(SnsClient client, @Value("${app.sms.sender-id:}") String senderId) {
        return new SnsSmsSender(client, senderId);
    }

    @Bean
    @ConditionalOnMissingBean(SmsSender.class)
    SmsSender disabledSmsSender() {
        return (phone, message) -> {
            throw new com.vpnexues.partner.service.SmsDeliveryException("SMS provider is not configured");
        };
    }
}
