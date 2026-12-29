package com.catchapp.server.auth;

import java.util.UUID;
import java.time.Instant;

import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.*;

import com.catchapp.server.dto.ErrorResponse;
import com.catchapp.server.exception.ErrorCode;

@RestController
@Profile("mock & !prod")
@RequestMapping("/api/auth/phone")
public class MockPhoneController {
    private final MockPhoneService service;
    private final MockAccountService accounts;

    private final MockAccessTokens tokens;

    public MockPhoneController(MockPhoneService service, MockAccountService accounts, MockAccessTokens tokens) {
        this.tokens = tokens;
        this.service = service;
        this.accounts = accounts;
    }

    public record CodeRequest(String phone) {}
    public record VerifyRequest(UUID challengeId, String code) {}
    public record SignupRequest(UUID verificationToken, String name, String termsVersion, String privacyVersion) {}

    @PostMapping("/request")
    public MockPhoneService.Issued request(@RequestBody CodeRequest request) {
        return service.issue(request.phone());
    }

    @PostMapping("/verify")
    public LoginResult verify(@RequestBody VerifyRequest request) {
        String phone = service.verify(request.challengeId(), request.code());
        return finish(accounts.verified(phone));
    }

    @PostMapping("/signup")
    public LoginResult signup(@RequestBody SignupRequest request) {
        return finish(accounts.signup(request.verificationToken(), request.name(),
                request.termsVersion(), request.privacyVersion()));
    }

    public record LoginResult(boolean verified, String nextStep, UUID verificationToken,
                              Long userId, String accessToken) {}

    private LoginResult finish(MockAccountService.Result result) {
        String accessToken = result.userId() == null ? null : tokens.issue(result.userId(), Instant.now());
        return new LoginResult(result.verified(), result.nextStep(), result.verificationToken(),
                result.userId(), accessToken);
    }

    @ExceptionHandler(MockPhoneService.Failure.class)
    public ResponseEntity<ErrorResponse> handleFailure(MockPhoneService.Failure failure) {
        return error(failure.error);
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ErrorResponse> handleMalformedInput() {
        return error(ErrorCode.INVALID_INPUT);
    }

    private ResponseEntity<ErrorResponse> error(ErrorCode code) {
        return ResponseEntity.status(code.getStatus()).body(ErrorResponse.from(code));
    }
}
