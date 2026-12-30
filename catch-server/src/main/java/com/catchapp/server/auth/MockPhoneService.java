package com.catchapp.server.auth;

import java.time.Clock;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

import com.catchapp.server.exception.ErrorCode;
import com.catchapp.server.phone.PhoneNumberNormalizer;

@Service
@Profile("mock & !prod")
public class MockPhoneService {
    private static final Set<String> TEST_PHONES = Set.of("01000000001", "01000000002", "01000000003");
    private static final String TEST_CODE = "123456";
    private static final int RESEND_SECONDS = 30;
    private static final int VALID_SECONDS = 180;

    private final Clock clock;
    private final Map<String, Challenge> challenges = new HashMap<>();

    private record Challenge(UUID id, Instant issuedAt) {}
    public record Issued(UUID challengeId, int resendAfterSeconds) {}

    public MockPhoneService() {
        this(Clock.systemUTC());
    }

    MockPhoneService(Clock clock) {
        this.clock = clock;
    }

    // 번호별로 최신 요청 하나만 보관한다.
    public synchronized Issued issue(String input) {
        String phone = PhoneNumberNormalizer.normalize(input);
        if (phone == null || !TEST_PHONES.contains(phone)) {
            throw new Failure(ErrorCode.INVALID_INPUT);
        }

        Instant now = clock.instant();
        Challenge previous = challenges.get(phone);
        if (previous != null && now.isBefore(previous.issuedAt().plusSeconds(RESEND_SECONDS))) {
            throw new Failure(ErrorCode.RATE_LIMITED);
        }

        Challenge challenge = new Challenge(UUID.randomUUID(), now);
        challenges.put(phone, challenge);
        return new Issued(challenge.id(), RESEND_SECONDS);
    }

    // 가상 번호 3개만 검색한다. 성공한 요청은 즉시 소진한다.
    public synchronized String verify(UUID id, String code) {
        for (String phone : TEST_PHONES) {
            Challenge challenge = challenges.get(phone);
            if (challenge == null || challenge.id() == null || !challenge.id().equals(id)) {
                continue;
            }
            if (!clock.instant().isBefore(challenge.issuedAt().plusSeconds(VALID_SECONDS))) {
                challenges.remove(phone);
                throw new Failure(ErrorCode.CODE_EXPIRED);
            }
            if (!TEST_CODE.equals(code)) {
                throw new Failure(ErrorCode.INVALID_CODE);
            }
            challenges.put(phone, new Challenge(null, challenge.issuedAt()));
            return phone;
        }
        throw new Failure(ErrorCode.INVALID_CODE);
    }

    static class Failure extends RuntimeException {
        final ErrorCode error;

        Failure(ErrorCode error) {
            super(error.getMessage());
            this.error = error;
        }
    }
}
