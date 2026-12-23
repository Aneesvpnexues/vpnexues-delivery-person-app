package com.vpnexues.partner.web;

import com.vpnexues.partner.service.AuthService;
import com.vpnexues.partner.common.ApiException;
import com.vpnexues.partner.web.dto.Dtos;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/v1/auth")
public class AuthController {
    private final AuthService service;

    public AuthController(AuthService service) {
        this.service = service;
    }

    @PostMapping("/signup/start")
    public Map<String, Object> signupStart() {
        throw legacy("Partner registration requires Firebase phone verification");
    }

    @PostMapping("/signup/verify")
    public ResponseEntity<Map<String, Object>> signupVerify() {
        throw legacy("Partner registration requires Firebase phone verification");
    }

    @PostMapping("/signup/firebase")
    public ResponseEntity<Map<String, Object>> signupFirebase(@Valid @RequestBody Dtos.FirebaseSignup body) {
        return ResponseEntity.status(201).body(service.signupWithFirebaseIdToken(body));
    }

    @PostMapping("/password")
    public Map<String, Object> setPassword() {
        throw legacy("Partner password authentication has been removed");
    }

    @PostMapping("/login")
    public Map<String, Object> login() {
        throw legacy("Partner sign-in requires Firebase phone verification");
    }

    @PostMapping("/login/otp/start")
    public Map<String, Object> loginOtpStart() {
        throw legacy("Partner sign-in requires Firebase phone verification");
    }

    @PostMapping("/login/otp/verify")
    public Map<String, Object> loginOtpVerify() {
        throw legacy("Partner sign-in requires Firebase phone verification");
    }

    @PostMapping("/login/firebase")
    public Map<String, Object> loginFirebase(@Valid @RequestBody Dtos.FirebaseExchange body) {
        return service.loginWithFirebaseIdToken(body.idToken());
    }

    @PostMapping("/password/reset/start")
    public Map<String, Object> passwordResetStart() {
        throw legacy("Partner password reset has been removed");
    }

    @PostMapping("/password/reset/verify")
    public Map<String, Object> passwordResetVerify() {
        throw legacy("Partner password reset has been removed");
    }

    @PostMapping("/refresh")
    public Map<String, Object> refresh(@Valid @RequestBody Dtos.RefreshBody body) {
        return service.refresh(body);
    }

    @PostMapping("/logout")
    public Map<String, Object> logout(@Valid @RequestBody Dtos.RefreshBody body) {
        return service.logout(body);
    }

    private ApiException legacy(String message) {
        return new ApiException(410, "PARTNER_PASSWORDLESS_AUTH_ONLY", message);
    }
}
