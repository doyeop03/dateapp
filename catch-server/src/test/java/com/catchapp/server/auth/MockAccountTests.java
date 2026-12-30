package com.catchapp.server.auth;

import java.time.Clock;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import java.time.Instant;

import com.catchapp.server.entity.User;
import com.catchapp.server.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;
import tools.jackson.databind.ObjectMapper;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ActiveProfiles("mock")
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:accounts",
        "spring.datasource.username=sa", "spring.datasource.password="})
class MockAccountTests {
    @Autowired WebApplicationContext context;
    @Autowired UserRepository users;

    @Test
    void signupAndReplay() throws Exception {
        var http = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
        String path = "/api/auth/phone/";
        ObjectMapper mapper = new ObjectMapper();
        String issued = http.perform(post(path + "request").contentType("application/json")
                .content("{\"phone\":\"01000000003\"}")).andReturn().getResponse().getContentAsString();
        String id = mapper.readTree(issued).get("challengeId").asString();
        String verified = http.perform(post(path + "verify").contentType("application/json")
                .content("{\"challengeId\":\"" + id + "\",\"code\":\"123456\"}"))
                .andExpect(jsonPath("$.nextStep").value("SIGNUP_REQUIRED"))
                .andExpect(jsonPath("$.accessToken").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        String token = mapper.readTree(verified).get("verificationToken").asString();
        String signup = """
                {"verificationToken":"%s","name":"Test","termsVersion":"mock-v1","privacyVersion":"mock-v1"}
                """.formatted(token);
        http.perform(post(path + "signup").contentType("application/json").content(signup.replace("mock-v1", "old")))
                .andExpect(status().isBadRequest());
        String login = http.perform(post(path + "signup").contentType("application/json").content(signup))
                .andExpect(jsonPath("$.nextStep").value("SIGNED_IN"))
                .andExpect(cookie().doesNotExist("JSESSIONID"))
                .andReturn().getResponse().getContentAsString();
        String jwt = mapper.readTree(login).get("accessToken").asString();
        long userId = users.findByPhoneNumber("01000000003").orElseThrow().getId();
        String session = "/api/auth/session";
        http.perform(get(session).header("Authorization", "Bearer " + jwt))
                .andExpect(status().isOk()).andExpect(jsonPath("$.userId").value(userId));
        http.perform(get(session)).andExpect(status().isUnauthorized());
        String expired = context.getBean(MockAccessTokens.class).issue(userId, Instant.now().minusSeconds(910));
        for (String invalid : new String[]{expired, token, jwt + "bad"}) {
            http.perform(get(session).header("Authorization", "Bearer " + invalid))
                    .andExpect(status().isUnauthorized());
        }
        for (var route : java.util.List.of(get("/users"), get("/users/1"), post("/users"),
                patch("/users/1/name"), delete("/users/1"))) {
            http.perform(route.header("Authorization", "Bearer " + jwt)).andExpect(status().isNotFound());
        }
        http.perform(post(path + "signup").contentType("application/json").content(signup))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void legacyMemberKeepsIdAndCanSignInAgain() {
        var user = users.save(new User("Park", "01000000001"));
        var accounts = new MockAccountService(users);
        var proof = accounts.verified(user.getPhoneNumber());
        assertThat(accounts.signup(proof.verificationToken(), "Park", "mock-v1", "mock-v1").userId())
                .isEqualTo(user.getId());
        var result = accounts.verified(user.getPhoneNumber());
        assertThat(result.nextStep()).isEqualTo("SIGNED_IN");
        assertThat(result.verificationToken()).isNull();
    }

    @Test
    void expiredProofCannotCreateAccount() {
        Clock clock = mock(Clock.class);
        when(clock.instant()).thenReturn(Instant.EPOCH);
        var accounts = new MockAccountService(users, clock);
        var proof = accounts.verified("01000000002");
        when(clock.instant()).thenReturn(Instant.EPOCH.plusSeconds(300));
        assertThatThrownBy(() -> accounts.signup(proof.verificationToken(), "Test", "mock-v1", "mock-v1"))
                .isInstanceOf(MockPhoneService.Failure.class);
        assertThat(users.existsByPhoneNumber("01000000002")).isFalse();
    }
}
