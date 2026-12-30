package com.catchapp.server.auth;

import java.util.Map;
import org.springframework.context.annotation.Profile;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Profile("mock & !prod")
public class MockSessionController {
    @GetMapping("/api/auth/session")
    public Map<String, Long> session(Authentication authentication) {
        return Map.of("userId", Long.valueOf(authentication.getName()));
    }
}
