package com.catchapp.server.dto;

import com.catchapp.server.phone.PhoneNumberNormalizer;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UserRequest(

    @NotBlank(message = "이름은 필수입니다.")
    @Size(max = 30, message = "이름은 30자 이하여야 합니다.")
    String name,

    @NotBlank(message = "전화번호는 필수입니다.")
    @Pattern(
        regexp = "^010[0-9]{8}$",
        message = "올바른 전화번호 형식이 아닙니다."
    )
    String phoneNumber

) {
    public UserRequest {
        phoneNumber = PhoneNumberNormalizer.normalize(phoneNumber);
    }
}