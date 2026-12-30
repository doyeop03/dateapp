package com.catchapp.server.dto;

import java.util.List;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;

public record RegisterContacts(
        @NotBlank @Size(max = 100) String requestId,
        @NotEmpty @Size(max = 50) List<@NotNull @Valid ContactRequest> contacts) {

    public record ContactRequest(@NotBlank @Size(max = 100) String clientItemId,
                          @NotBlank @Size(max = 50) String contactLabel,
                          @NotNull @Size(max = 40) String phone) {}

    public enum RegistrationOutcome { ACCEPTED, DUPLICATE, INVALID_PHONE, SELF_REGISTRATION }
    public record RegistrationResult(String clientItemId, RegistrationOutcome outcome, Long registrationId) {}
    public record RegisterContactsResponse(List<RegistrationResult> results) {}
}
