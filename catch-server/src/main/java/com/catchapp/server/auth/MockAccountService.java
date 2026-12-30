package com.catchapp.server.auth;

import java.time.Clock;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;
import com.catchapp.server.entity.User;
import com.catchapp.server.exception.ErrorCode;
import com.catchapp.server.repository.UserRepository;

@Service
@Profile("mock & !prod")
public class MockAccountService {
    static final String VERSION = "mock-v1";
    private final UserRepository users;
    private final Clock clock;
    private final Map<UUID, Proof> pending = new HashMap<>();

    private record Proof(String phone, Instant expiresAt) {}
    public record Result(boolean verified, String nextStep, UUID verificationToken, Long userId) {}

    @org.springframework.beans.factory.annotation.Autowired
    public MockAccountService(UserRepository users) {
        this(users, Clock.systemUTC());
    }

    MockAccountService(UserRepository users, Clock clock) {
        this.users = users;
        this.clock = clock;
    }

    // Only the phone returned by the mock verifier is accepted.
    synchronized Result verified(String phone) {
        pending.values().removeIf(proof -> proof.phone().equals(phone));
        User user = users.findByPhoneNumber(phone).orElse(null);
        if (user != null && user.hasConsent(VERSION)) {
            return new Result(true, "SIGNED_IN", null, user.getId());
        }

        UUID token = UUID.randomUUID();
        pending.put(token, new Proof(phone, clock.instant().plusSeconds(300)));
        return new Result(true, "SIGNUP_REQUIRED", token, null);
    }

    synchronized Result signup(UUID token, String name, String termsVersion, String privacyVersion) {
        if (name == null || name.isBlank() || name.strip().length() > 30
                || !VERSION.equals(termsVersion) || !VERSION.equals(privacyVersion)) {
            throw new MockPhoneService.Failure(ErrorCode.INVALID_INPUT);
        }
        Proof proof = pending.remove(token);
        if (proof == null || !clock.instant().isBefore(proof.expiresAt())) {
            throw new MockPhoneService.Failure(ErrorCode.UNAUTHENTICATED);
        }

        User user = users.findByPhoneNumber(proof.phone())
                .orElseGet(() -> new User(name.strip(), proof.phone()));
        if (user.hasConsent(VERSION)) {
            throw new MockPhoneService.Failure(ErrorCode.CONFLICT);
        }
        user.changeName(name.strip());
        user.acceptTerms(VERSION);
        User saved = users.save(user);
        return new Result(true, "SIGNED_IN", null, saved.getId());
    }
}
