package com.catchapp.server.controller;

import com.catchapp.server.dto.ErrorResponse;
import com.catchapp.server.dto.RegistrationPage;
import com.catchapp.server.dto.CancelRegistration;
import com.catchapp.server.dto.RegisterContacts;
import com.catchapp.server.exception.ErrorCode;
import com.catchapp.server.service.RegistrationService;
import jakarta.validation.Valid;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("mock & !prod")
public class RegistrationController {
    private final RegistrationService service;

    public RegistrationController(RegistrationService service) {
        this.service = service;
    }

    @PostMapping("/api/registrations")
    public RegisterContacts.RegisterContactsResponse register(Authentication auth,
            @Valid @RequestBody RegisterContacts request) {
        return service.register(Long.valueOf(auth.getName()), request);
    }

    @GetMapping("/api/registrations")
    public RegistrationPage list(Authentication auth, @RequestParam(defaultValue = "20") int limit,
            @RequestParam(required = false) String cursor) {
        return service.list(Long.valueOf(auth.getName()), limit, cursor);
    }

    @PostMapping("/api/registrations/{id}/cancel")
    public CancelRegistration.CancellationResult cancel(Authentication auth, @PathVariable Long id,
            @Valid @RequestBody CancelRegistration request) {
        return service.cancel(Long.valueOf(auth.getName()), id, request.requestId());
    }

    @ExceptionHandler(RegistrationService.CancellationDenied.class)
    public ResponseEntity<ErrorResponse> cancellationDenied() {
        return ResponseEntity.status(409).body(ErrorResponse.from(ErrorCode.REGISTRATION_LOCKED));
    }

    @ExceptionHandler(RegistrationService.InvalidPage.class)
    public ResponseEntity<ErrorResponse> invalidPage() {
        return ResponseEntity.badRequest().body(ErrorResponse.from(ErrorCode.INVALID_INPUT));
    }

    @ExceptionHandler(RegistrationService.RegistrationNotFound.class)
    public ResponseEntity<ErrorResponse> notFound() {
        return ResponseEntity.status(404).body(ErrorResponse.from(ErrorCode.NOT_FOUND));
    }

    @ExceptionHandler(RegistrationService.RequestConflict.class)
    public ResponseEntity<ErrorResponse> conflict() {
        return ResponseEntity.status(409).body(ErrorResponse.from(ErrorCode.CONFLICT));
    }
}
