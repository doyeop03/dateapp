package com.catchapp.server.phone;

public final class PhoneNumberNormalizer {

    private PhoneNumberNormalizer() {
    }

    // 잘못된 입력은 그대로 남겨 Bean Validation에서 거부한다.
    public static String normalize(String input) {
        if (input == null) {
            return null;
        }

        String number = input.strip();
        if (number.matches("(?:010|\\+82[ -]?10)[ -]?[0-9]{4}[ -]?[0-9]{4}")) {
            String digits = number.replace("-", "").replace(" ", "");
            return digits.startsWith("+82") ? "0" + digits.substring(3) : digits;
        }
        return number;
    }
}
