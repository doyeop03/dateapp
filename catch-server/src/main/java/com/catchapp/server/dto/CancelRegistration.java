package com.catchapp.server.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record CancelRegistration(@NotBlank @Size(max = 100) String requestId) {
    public record CancellationResult(boolean success) {}
}
