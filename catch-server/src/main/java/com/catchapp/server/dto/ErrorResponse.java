package com.catchapp.server.dto;

import com.catchapp.server.exception.ErrorCode;

public record ErrorResponse(
    ErrorCode code,
    String message
) {

    public static ErrorResponse from(ErrorCode errorCode) {
        return new ErrorResponse(
            errorCode,
            errorCode.getMessage()
        );
    }
}