package com.catchapp.server;

import com.catchapp.server.dto.UserRequest;
import com.catchapp.server.exception.DuplicatePhoneNumberException;
import com.catchapp.server.service.UserService;
import jakarta.validation.ConstraintViolationException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullAndEmptySource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

import static org.assertj.core.api.Assertions.*;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:phones",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.jpa.hibernate.ddl-auto=create-drop"
})
@Transactional
class PhoneNumberTests {
    @Autowired
    UserService users;

    @ParameterizedTest
    @ValueSource(strings = {"01012345678", "010-1234-5678", "+821012345678", " +82 10 1234 5678 "})
    void sameLocalNumber(String input) {
        assertThat(new UserRequest("Test", input).phoneNumber()).isEqualTo("01012345678");
    }

    @Test
    void duplicateAcrossFormats() {
        var saved = users.createUser(new UserRequest("Test", "+82-10-1234-5678"));
        assertThat(saved.phoneNumber()).isEqualTo("01012345678");
        assertThatThrownBy(() -> users.createUser(new UserRequest("Other", "010-1234-5678")))
                .isInstanceOf(DuplicatePhoneNumberException.class);
    }

    @ParameterizedTest
    @NullAndEmptySource
    @ValueSource(strings = {" ", "+8201012345678", "0101234", "010abc12345678", "010--1234-5678", "01112345678"})
    void invalidNumber(String input) {
        assertThatThrownBy(() -> users.createUser(new UserRequest("Test", input)))
                .isInstanceOf(ConstraintViolationException.class);
    }
}
