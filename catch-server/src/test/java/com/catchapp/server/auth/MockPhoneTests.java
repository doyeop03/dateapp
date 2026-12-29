package com.catchapp.server.auth;

import java.time.Clock;
import java.time.Instant;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;
import tools.jackson.databind.ObjectMapper;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@ActiveProfiles("mock")
@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:mockphone",
        "spring.datasource.username=sa", "spring.datasource.password="})
class MockPhoneTests {
    @Autowired WebApplicationContext context;

    @Test
    void localFlow() throws Exception {
        MockMvc http = MockMvcBuilders.webAppContextSetup(context).build();
        String issue = "/api/auth/phone/request";
        String verify = "/api/auth/phone/verify";
        http.perform(post(issue).contentType("application/json").content("{\"phone\":\"01012345678\"}"))
                .andExpect(status().isBadRequest());
        String json = http.perform(post(issue).contentType("application/json").content("{\"phone\":\"+82 10 0000 0001\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.code").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        String id = new ObjectMapper().readTree(json).get("challengeId").asString();
        http.perform(post(issue).contentType("application/json").content("{\"phone\":\"01000000001\"}"))
                .andExpect(status().isTooManyRequests());
        String body = "{\"challengeId\":\"" + id + "\",\"code\":\"123456\"}";
        http.perform(post(verify).contentType("application/json").content(body.replace("123456\"", "000000\"")))
                .andExpect(jsonPath("$.code").value("INVALID_CODE"));
        http.perform(post(verify).contentType("application/json").content(body))
                .andExpect(jsonPath("$.verified").value(true));
        http.perform(post(verify).contentType("application/json").content(body))
                .andExpect(status().isBadRequest());
    }

    @Test
    void resendAndExpiry() {
        Clock clock = mock(Clock.class);
        when(clock.instant()).thenReturn(Instant.EPOCH);
        MockPhoneService service = new MockPhoneService(clock);
        UUID old = service.issue("01000000002").challengeId();
        when(clock.instant()).thenReturn(Instant.EPOCH.plusSeconds(30));
        UUID current = service.issue("01000000002").challengeId();
        assertThatThrownBy(() -> service.verify(old, "123456")).hasMessage("인증번호를 확인해 주세요.");
        when(clock.instant()).thenReturn(Instant.EPOCH.plusSeconds(210));
        assertThatThrownBy(() -> service.verify(current, "123456")).hasMessage("인증번호가 만료되었습니다.");
    }
}
