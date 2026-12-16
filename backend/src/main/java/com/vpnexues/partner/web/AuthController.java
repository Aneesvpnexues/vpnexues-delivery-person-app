package com.vpnexues.partner.web;

import com.vpnexues.partner.service.AuthService;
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

    @PostMapping("/signup/firebase")
    public ResponseEntity<Map<String, Object>> firebaseSignup(@Valid @RequestBody Dtos.FirebaseSignup body) {
        return ResponseEntity.status(201).body(service.firebaseSignup(body));
    }

    @PostMapping("/login")
    public Map<String, Object> login(@Valid @RequestBody Dtos.LoginBody body) {
        return service.login(body);
    }

    @PostMapping("/login/firebase")
    public Map<String, Object> firebaseLogin(@Valid @RequestBody Dtos.FirebaseLogin body) {
        return service.firebaseLogin(body);
    }

    @PostMapping("/password")
    public Map<String, Object> setPassword(@Valid @RequestBody Dtos.PasswordBody body) {
        return service.setPassword(body);
    }

    @PostMapping("/password/reset/firebase")
    public Map<String, Object> firebasePasswordReset(@Valid @RequestBody Dtos.FirebasePasswordReset body) {
        return service.firebasePasswordReset(body);
    }

    @PostMapping("/refresh")
    public Map<String, Object> refresh(@Valid @RequestBody Dtos.RefreshBody body) {
        return service.refresh(body);
    }

    @PostMapping("/logout")
    public Map<String, Object> logout(@Valid @RequestBody Dtos.RefreshBody body) {
        return service.logout(body);
    }
}
