package com.vpnexues.partner.service;

/** Delivers a one-time authentication message to an E.164 destination. */
public interface SmsSender {
    void send(String e164Phone, String message);
}
