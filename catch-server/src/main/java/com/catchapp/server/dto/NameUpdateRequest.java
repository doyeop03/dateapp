package com.catchapp.server.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record NameUpdateRequest(

    @NotBlank(message = "이름은 필수입니다.")
    @Size(max = 30, message = "이름은 30자 이하여야 합니다.")
    String name

) {
    public NameUpdateRequest {
        if (name != null) name = name.strip();
    }
}